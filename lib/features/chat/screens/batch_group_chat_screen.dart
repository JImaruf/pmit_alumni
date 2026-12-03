import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pmit_alumni/core/helper/pmit_batch_helper.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import 'package:pmit_alumni/data/models/message_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import '../../search/alumni_profile_screen.dart';

class BatchGroupChatScreen extends ConsumerStatefulWidget {
  final BatchGroup group;
  final UserModel me;

  const BatchGroupChatScreen({
    super.key,
    required this.group,
    required this.me,
  });

  @override
  ConsumerState<BatchGroupChatScreen> createState() =>
      _BatchGroupChatScreenState();
}

class _BatchGroupChatScreenState extends ConsumerState<BatchGroupChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  final List<BatchGroupMessage> _olderMessages = [];
  bool _loadingOlder = false;
  bool _hasMore = true;
  bool _sending = false;

  static const int _pageSize = 30;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _markRead();
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _markRead() {
    ref
        .read(chatRepoProvider)
        .markBatchGroupRead(widget.group.id, widget.me.id);
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients || _loadingOlder || !_hasMore) return;
    // In reverse: true ListView, maxScrollExtent is the top (oldest messages)
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      _loadOlderMessages();
    }
  }

  Future<void> _loadOlderMessages() async {
    final liveMsgs =
        ref
            .read(batchGroupMessagesStreamProvider(widget.group.id))
            .valueOrNull ??
        [];
    if (_olderMessages.isEmpty && liveMsgs.length < 40) {
      setState(() => _hasMore = false);
      return;
    }
    final combined = _mergeMessages(liveMsgs, _olderMessages);
    if (combined.isEmpty) return;

    final oldest = combined.last;
    setState(() => _loadingOlder = true);
    try {
      final fetched = await ref
          .read(chatRepoProvider)
          .fetchOlderBatchMessages(
            widget.group.id,
            beforeSentAt: oldest.sentAt,
            limit: _pageSize,
          );
      if (!mounted) return;
      setState(() {
        _olderMessages.addAll(fetched);
        if (fetched.length < _pageSize) {
          _hasMore = false;
        }
        _loadingOlder = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingOlder = false);
      }
    }
  }

  List<BatchGroupMessage> _mergeMessages(
    List<BatchGroupMessage> live,
    List<BatchGroupMessage> older, [
    Map<String, UserModel>? memberMap,
  ]) {
    final map = <String, BatchGroupMessage>{};
    for (final m in older) {
      map[m.id] = m;
    }
    for (final m in live) {
      map[m.id] = m;
    }
    final list = map.values.map((m) {
      final profile = memberMap?[m.senderId];
      if (profile == null) return m;
      return m.copyWith(
        senderName: profile.name,
        senderAvatarUrl: profile.avatarUrl,
        senderColorIndex: profile.colorIndex,
      );
    }).toList();
    list.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return list;
  }

  Future<void> _sendText() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    _ctrl.clear();
    setState(() => _sending = true);
    try {
      await ref
          .read(chatRepoProvider)
          .sendBatchText(
            groupId: widget.group.id,
            sender: widget.me,
            text: text,
          );
      _markRead();
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (mounted) {
        _ctrl.text = text;
        AppToast.error('Failed to send message: $e');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (picked == null || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(chatRepoProvider)
          .sendBatchImage(
            groupId: widget.group.id,
            sender: widget.me,
            file: File(picked.path),
          );
      _markRead();
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error('Failed to send image: $e');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _openMemberProfile(String senderId, Map<String, UserModel> memberMap) {
    final user = memberMap[senderId];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => user != null
            ? AlumniProfileScreen(alumni: user)
            : AlumniProfileScreen(userId: senderId),
      ),
    );
  }

  void _showMembersSheet(List<UserModel> members) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  _BatchAvatar(batch: widget.group.batch, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.group.displayName, style: T.h3),
                        Text(
                          '${members.length} approved ${members.length == 1 ? 'member' : 'members'}',
                          style: T.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: members.isEmpty
                  ? Center(
                      child: Text('No approved members found', style: T.small),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: members.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final m = members[i];
                        final isMe = m.id == widget.me.id;
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AlumniProfileScreen(alumni: m),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.background.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                AvatarWidget(
                                  initials: m.initials,
                                  color: m.color,
                                  size: 42,
                                  imageUrl: m.avatarUrl,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isMe ? '${m.name} (You)' : m.name,
                                        style: T.t2,
                                      ),
                                      if (m.role != null && m.role!.isNotEmpty)
                                        Text(
                                          m.company != null &&
                                                  m.company!.isNotEmpty
                                              ? '${m.role!} at ${m.company!}'
                                              : m.role!,
                                          style: T.caption,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.textMuted,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Defense-in-depth access guard in addition to Supabase RLS
    if (!widget.me.isApproved || widget.me.batch != widget.group.batch) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_rounded,
              color: AppColors.primary,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(widget.group.displayName, style: T.h3),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.textMuted,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text('Access Restricted', style: T.t1),
                const SizedBox(height: 6),
                Text(
                  'Only approved alumni belonging to ${widget.group.displayName} can access this group.',
                  style: T.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Automatically mark incoming messages read while viewing the group
    ref.listen<AsyncValue<List<BatchGroupMessage>>>(
      batchGroupMessagesStreamProvider(widget.group.id),
      (prev, next) {
        if (next.hasValue && (next.value?.isNotEmpty ?? false)) {
          _markRead();
        }
      },
    );

    final msgsAsync = ref.watch(
      batchGroupMessagesStreamProvider(widget.group.id),
    );
    final membersAsync = ref.watch(batchMembersProvider(widget.group.batch));
    final members = membersAsync.valueOrNull ?? [];
    final memberMap = {for (final m in members) m.id: m};

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_rounded,
            color: AppColors.primary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _showMembersSheet(members),
          child: Row(
            children: [
              _BatchAvatar(batch: widget.group.batch, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(widget.group.displayName, style: T.t2),
                        const SizedBox(width: 6),
                        BatchPill(batch: widget.group.batch),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      membersAsync.hasValue
                          ? '${members.length} ${members.length == 1 ? 'member' : 'members'} · Tap to view'
                          : 'Batch Group Chat',
                      style: T.caption.copyWith(color: AppColors.success),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          // Messages list
          Expanded(
            child: msgsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Error loading messages: $e', style: T.small),
                ),
              ),
              data: (liveMsgs) {
                final msgs = _mergeMessages(
                  liveMsgs,
                  _olderMessages,
                  memberMap,
                );

                // If live stream already returned fewer than 40 items and we haven't paged, no older pages exist
                final hasOlderPages =
                    _hasMore && (liveMsgs.length >= 40 || _olderMessages.isNotEmpty);

                if (msgs.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _BatchAvatar(batch: widget.group.batch, size: 64),
                          const SizedBox(height: 14),
                          Text(
                            'Welcome to ${widget.group.displayName}!',
                            style: T.t1,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Start the conversation with your ${widget.group.batch} batchmates.',
                            style: T.small,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollCtrl,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  itemCount: msgs.length + (hasOlderPages && _loadingOlder ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i >= msgs.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      );
                    }

                    final msg = msgs[i];
                    final prevOlder = i + 1 < msgs.length ? msgs[i + 1] : null;
                    final showDateHeader =
                        prevOlder == null ||
                        !_isSameDay(msg.sentAt.toLocal(), prevOlder.sentAt.toLocal());

                    return Column(
                      children: [
                        if (showDateHeader)
                          _DateDivider(date: msg.sentAt.toLocal()),
                        _GroupMessageBubble(
                          msg: msg,
                          isMe: msg.isMe(widget.me.id),
                          onSenderTap: () =>
                              _openMemberProfile(msg.senderId, memberMap),
                          onImageTap: msg.isImage && msg.imageUrl != null
                              ? () => _showFullImage(msg.imageUrl!)
                              : null,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // Input bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.borderLight)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _sending ? null : _sendImage,
                    child: Container(
                      width: 40,
                      height: 40,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.image_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: (_) => _sendText(),
                      textCapitalization: TextCapitalization.sentences,
                      style: T.b2.copyWith(color: AppColors.textDark),
                      decoration: InputDecoration(
                        hintText: 'Message ${widget.group.displayName}…',
                        hintStyle: T.b2.copyWith(color: AppColors.textHint),
                        filled: true,
                        fillColor: AppColors.inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sending ? null : _sendText,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryLight],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: _sending
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showFullImage(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _BatchAvatar extends StatelessWidget {
  final String batch;
  final double size;

  const _BatchAvatar({required this.batch, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        PmitBatchHelper.shortLabel(batch),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

class _DateDivider extends StatelessWidget {
  final DateTime date;
  const _DateDivider({required this.date});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diffDays = today.difference(target).inDays;

    final String label;
    if (diffDays == 0) {
      label = 'Today';
    } else if (diffDays == 1) {
      label = 'Yesterday';
    } else {
      label = DateFormat('MMM d, yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.primaryTint.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: T.caption.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupMessageBubble extends StatelessWidget {
  final BatchGroupMessage msg;
  final bool isMe;
  final VoidCallback onSenderTap;
  final VoidCallback? onImageTap;

  const _GroupMessageBubble({
    required this.msg,
    required this.isMe,
    required this.onSenderTap,
    this.onImageTap,
  });

  @override
  Widget build(BuildContext context) {
    final maxBubbleWidth = MediaQuery.of(context).size.width * 0.7;

    if (isMe) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: msg.isImage ? _imageContent(true) : _textContent(true),
            ),
          ],
        ),
      );
    }

    // Incoming message from another batch member: shows avatar + sender name
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GestureDetector(
            onTap: onSenderTap,
            child: AvatarWidget(
              initials: msg.senderInitials,
              color: msg.senderColor,
              size: 32,
              imageUrl: msg.senderAvatarUrl,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onSenderTap,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 3),
                    child: Text(
                      msg.senderName,
                      style: T.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Container(
                  constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(4),
                      bottomRight: Radius.circular(16),
                    ),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: msg.isImage
                      ? _imageContent(false)
                      : _textContent(false),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _textContent(bool isMe) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          msg.text ?? '',
          style: T.b2.copyWith(color: isMe ? Colors.white : AppColors.textDark),
        ),
        const SizedBox(height: 3),
        Text(
          msg.timeLabel,
          style: T.caption.copyWith(
            color: isMe
                ? Colors.white.withValues(alpha: 0.7)
                : AppColors.textMuted,
            fontSize: 10,
          ),
        ),
      ],
    ),
  );

  Widget _imageContent(bool isMe) => GestureDetector(
    onTap: onImageTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          child: CachedNetworkImage(
            imageUrl: msg.imageUrl!,
            width: 220,
            height: 180,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(
              width: 220,
              height: 180,
              color: AppColors.primaryTint,
              child: const Center(child: CircularProgressIndicator()),
            ),
            errorWidget: (_, __, ___) => Container(
              width: 220,
              height: 120,
              color: AppColors.inputFill,
              child: const Icon(
                Icons.broken_image_rounded,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
          child: Text(
            msg.timeLabel,
            style: T.caption.copyWith(
              color: isMe
                  ? Colors.white.withValues(alpha: 0.7)
                  : AppColors.textMuted,
              fontSize: 10,
            ),
          ),
        ),
      ],
    ),
  );
}
