import 'dart:developer';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/data/models/message_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import '../../search/alumni_profile_screen.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final UserModel other;
  final UserModel me;
  final String? chatId;
  const ChatScreen({
    super.key,
    required this.other,
    required this.me,
    this.chatId,
  });

  @override
  ConsumerState<ChatScreen> createState() => _State();
}

class _State extends ConsumerState<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String? _chatId;
  bool _resolvingChat = false;
  bool _sending = false;
  bool _initialScrolled = false;

  @override
  void initState() {
    super.initState();
    _chatId = widget.chatId;
    if (_chatId == null) {
      _resolveChat();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _chatId != null) {
          _markSeen(_chatId!);
        }
      });
    }
  }

  void _markSeen(String chatId, {DateTime? messageTime}) {
    ref
        .read(chatReadProvider(widget.me.id).notifier)
        .markSeen(chatId, messageTime: messageTime);
  }

  Future<void> _resolveChat() async {
    // 1. Check local threads first
    final threads = ref.read(threadsProvider(widget.me.id)).value;
    if (threads != null) {
      for (final t in threads) {
        if (t.participantIds.contains(widget.other.id)) {
          _markSeen(t.id, messageTime: t.lastMessageAt);
          if (mounted) setState(() => _chatId = t.id);
          return;
        }
      }
    }

    // 2. Query backend for existing thread
    setState(() => _resolvingChat = true);
    try {
      final cid = await ref
          .read(chatRepoProvider)
          .findThreadId(widget.me.id, widget.other.id);
      if (cid != null) {
        _markSeen(cid);
      }
      if (mounted) {
        setState(() {
          _chatId = cid;
          _resolvingChat = false;
        });
      }
    } catch (e) {
      log('ChatScreen._resolveChat error: $e');
      if (mounted) setState(() => _resolvingChat = false);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        if (animate) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
          );
        } else {
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        }
      }
    });
  }

  Future<void> _sendText() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    _ctrl.clear();
    setState(() => _sending = true);
    try {
      final cid = await ref
          .read(chatRepoProvider)
          .sendText(
            cid: _chatId,
            senderId: widget.me.id,
            otherUid: widget.other.id,
            text: text,
          );
      if (_chatId == null) {
        log(
          'ChatScreen created new chatId=$cid for ${widget.me.id} and ${widget.other.id}',
        );
        setState(() => _chatId = cid);
      }
      _markSeen(cid);
      _scrollToBottom(animate: true);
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
      final cid = await ref
          .read(chatRepoProvider)
          .sendImage(
            cid: _chatId,
            senderId: widget.me.id,
            otherUid: widget.other.id,
            file: File(picked.path),
          );
      if (_chatId == null) {
        log(
          'ChatScreen created new chatId=$cid for ${widget.me.id} and ${widget.other.id}',
        );
        setState(() => _chatId = cid);
      }
      _markSeen(cid);
      _scrollToBottom(animate: true);
    } catch (e) {
      if (mounted) {
        AppToast.error('Failed to send image: $e');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Listen for incoming thread updates / creation from the other user
    ref.listen<AsyncValue<List<ChatThread>>>(threadsProvider(widget.me.id), (
      prev,
      next,
    ) {
      if (next.hasValue) {
        for (final t in next.value!) {
          if (t.participantIds.contains(widget.other.id)) {
            if (_chatId == null) {
              setState(() => _chatId = t.id);
            }
            _markSeen(t.id, messageTime: t.lastMessageAt);
            break;
          }
        }
      }
    });

    if (_chatId != null) {
      ref.listen<AsyncValue<List<MessageModel>>>(messagesProvider(_chatId!), (
        prev,
        next,
      ) {
        if (next.hasValue && next.value!.isNotEmpty) {
          _markSeen(_chatId!, messageTime: next.value!.last.sentAt);
        }
      });
    }

    final msgsAsync = _chatId == null
        ? const AsyncValue.data(<MessageModel>[])
        : ref.watch(messagesProvider(_chatId!));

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
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AlumniProfileScreen(alumni: widget.other),
            ),
          ),
          child: Row(
            children: [
              AvatarWidget(
                initials: widget.other.initials,
                color: widget.other.color,
                size: 36,
                imageUrl: widget.other.avatarUrl,
                dot: false,
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.other.name, style: T.t2),
                  const SizedBox(height: 4),
                  Text(
                    widget.other.batch,
                    style: T.caption.copyWith(color: AppColors.success),
                  ),
                ],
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
          // Messages
          Expanded(
            child: _resolvingChat
                ? const Center(child: CircularProgressIndicator())
                : msgsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) =>
                        Center(child: Text('Error: $e', style: T.small)),
                    data: (msgs) {
                      if (msgs.isNotEmpty) {
                        if (!_initialScrolled) {
                          _initialScrolled = true;
                          _scrollToBottom(animate: false);
                        } else {
                          _scrollToBottom(animate: true);
                        }
                      }
                      if (msgs.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AlumniProfileScreen(
                                      alumni: widget.other,
                                    ),
                                  ),
                                ),
                                child: AvatarWidget(
                                  initials: widget.other.initials,
                                  color: widget.other.color,
                                  size: 64,
                                  imageUrl: widget.other.avatarUrl,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Say hello to ${widget.other.name.split(' ').first}!',
                                style: T.small,
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        itemCount: msgs.length,
                        itemBuilder: (_, i) =>
                            _Bubble(msg: msgs[i], meId: widget.me.id),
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
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Image picker button
                  GestureDetector(
                    onTap: _sending ? null : _sendImage,
                    child: Container(
                      width: 40,
                      height: 40,
                      margin: const EdgeInsets.only(right: 8, bottom: 2),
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
                  // Text input
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 3,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      textCapitalization: TextCapitalization.sentences,
                      style: T.b2.copyWith(color: AppColors.textDark),
                      decoration: InputDecoration(
                        hintText: 'Type a message…',
                        hintStyle: T.b2.copyWith(color: AppColors.textHint),
                        filled: true,
                        fillColor: AppColors.inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Send button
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
}

class _Bubble extends StatelessWidget {
  final MessageModel msg;
  final String meId;
  const _Bubble({required this.msg, required this.meId});

  @override
  Widget build(BuildContext context) {
    final isMe = msg.isMe(meId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.72,
            ),
            decoration: BoxDecoration(
              gradient: isMe
                  ? const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryLight],
                    )
                  : null,
              color: isMe ? null : AppColors.surface,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isMe ? 16 : 4),
                bottomRight: Radius.circular(isMe ? 4 : 16),
              ),
              border: isMe ? null : Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.08),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: msg.isImage ? _imageBubble(isMe) : _textBubble(isMe),
          ),
        ],
      ),
    );
  }

  Widget _textBubble(bool isMe) => Padding(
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
            color: isMe ? Colors.white.withOpacity(0.65) : AppColors.textMuted,
            fontSize: 10,
          ),
        ),
      ],
    ),
  );

  Widget _imageBubble(bool isMe) => Column(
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
          errorWidget: (_, __, ___) => const Icon(
            Icons.broken_image_rounded,
            color: AppColors.textMuted,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        child: Text(
          msg.timeLabel,
          style: T.caption.copyWith(
            color: isMe ? Colors.white.withOpacity(0.65) : AppColors.textMuted,
            fontSize: 10,
          ),
        ),
      ),
    ],
  );
}
