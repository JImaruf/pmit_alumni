import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import '../../search/alumni_profile_screen.dart';
import 'chat_screen.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounceTimer;
  String _query = '';
  bool _isSearching = false;
  bool _searchLoading = false;
  List<UserModel> _searchResults = [];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    final trimmed = val.trim();
    _debounceTimer?.cancel();

    if (trimmed.isEmpty) {
      setState(() {
        _query = '';
        _isSearching = false;
        _searchLoading = false;
        _searchResults = [];
      });
      return;
    }

    setState(() {
      _query = trimmed;
      _isSearching = true;
      _searchLoading = true;
    });

    _debounceTimer = Timer(const Duration(milliseconds: 300), () async {
      final me = ref.read(meProvider);
      try {
        final results = await ref
            .read(userRepoProvider)
            .searchUsersServerSide(trimmed, excludeId: me?.id);

        if (mounted && _query == trimmed) {
          setState(() {
            _searchResults = results;
            _searchLoading = false;
          });
        }
      } catch (e) {
        if (mounted && _query == trimmed) {
          setState(() => _searchLoading = false);
        }
      }
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _debounceTimer?.cancel();
    setState(() {
      _query = '';
      _isSearching = false;
      _searchLoading = false;
      _searchResults = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final inboxAsync = ref.watch(inboxConversationsProvider(me.id));

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header & Search Bar ─────────────────────────────────
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Messages', style: T.h3),
                    // if (!_isSearching && (inboxAsync.value?.isNotEmpty ?? false))
                    //   Container(
                    //     padding: const EdgeInsets.symmetric(
                    //       horizontal: 8,
                    //       vertical: 2,
                    //     ),
                    //     decoration: BoxDecoration(
                    //       color: AppColors.primaryTint,
                    //       borderRadius: BorderRadius.circular(12),
                    //     ),
                    //     child: Text(
                    //       '${inboxAsync.value!.length}',
                    //       style: T.caption.copyWith(
                    //         color: AppColors.primary,
                    //         fontWeight: FontWeight.w700,
                    //       ),
                    //     ),
                    //   ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  style: T.b2.copyWith(color: AppColors.textDark),
                  decoration: InputDecoration(
                    hintText: 'Search alumni to chat…',
                    hintStyle: T.b2.copyWith(color: AppColors.textHint),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.textMuted,
                      size: 20,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.textMuted,
                              size: 18,
                            ),
                            onPressed: _clearSearch,
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.inputFill,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // ── Body: Search Results or Conversation Inbox ──────────
          Expanded(
            child: _isSearching
                ? _buildSearchResults(me, inboxAsync.value ?? [])
                : _buildInbox(me, inboxAsync),
          ),
        ],
      ),
    );
  }

  // ── Search Results View (Independent of Inbox) ─────────────────
  Widget _buildSearchResults(UserModel me, List<InboxItem> currentInbox) {
    if (_searchLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.person_search_rounded,
                color: AppColors.textMuted,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text('No alumni found', style: T.t2),
              const SizedBox(height: 4),
              Text(
                'No registered alumni match "$_query".',
                style: T.caption,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    // Map existing conversation thread IDs for fast lookup
    final threadMap = <String, String>{};
    for (final item in currentInbox) {
      threadMap[item.otherUser.id] = item.thread.id;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            'Search Results (${_searchResults.length})',
            style: T.caption.copyWith(
              color: AppColors.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            itemCount: _searchResults.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final other = _searchResults[i];
              final existingChatId = threadMap[other.id];

              return Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      _clearSearch();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            other: other,
                            me: me,
                            chatId: existingChatId,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    AlumniProfileScreen(alumni: other),
                              ),
                            ),
                            child: AvatarWidget(
                              initials: other.initials,
                              color: other.color,
                              size: 46,
                              imageUrl: other.avatarUrl,
                              dot: false,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(other.name, style: T.t2),
                                    ),
                                    BatchPill(batch: other.batch),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  (other.role != null && other.role!.isNotEmpty)
                                      ? (other.company != null &&
                                                other.company!.isNotEmpty
                                            ? '${other.role!} at ${other.company!}'
                                            : other.role!)
                                      : 'Tap to start conversation',
                                  style: T.caption,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: AppColors.primary,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── Conversation Inbox View (Existing Conversations Only) ───────
  Widget _buildInbox(UserModel me, AsyncValue<List<InboxItem>> inboxAsync) {
    final readMap = ref.watch(chatReadProvider(me.id));

    return inboxAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.red,
                size: 40,
              ),
              const SizedBox(height: 8),
              Text('Failed to load conversations: $e', style: T.small),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => ref.refresh(inboxConversationsProvider(me.id)),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (conversations) {
        if (conversations.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(
                      color: AppColors.primaryTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: AppColors.primary,
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('No conversations yet', style: T.t1),
                  const SizedBox(height: 6),
                  Text(
                    'Search for alumni above to start your first conversation.',
                    style: T.caption.copyWith(color: AppColors.textMuted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () =>
              ref.refresh(inboxConversationsProvider(me.id).future),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: conversations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final item = conversations[i];
              final other = item.otherUser;
              final thread = item.thread;
              final lastAt = thread.lastMessageAt?.toUtc();
              final lastSeen = readMap[thread.id];
              final isUnread =
                  lastAt != null &&
                  thread.lastSenderId != me.id &&
                  (lastSeen == null || lastAt.isAfter(lastSeen));

              return Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isUnread
                        ? AppColors.primary.withValues(alpha: 0.35)
                        : AppColors.border,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      ref
                          .read(chatReadProvider(me.id).notifier)
                          .markSeen(
                            thread.id,
                            messageTime: thread.lastMessageAt,
                          );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            other: other,
                            me: me,
                            chatId: thread.id,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    AlumniProfileScreen(alumni: other),
                              ),
                            ),
                            child: AvatarWidget(
                              initials: other.initials,
                              color: other.color,
                              size: 48,
                              imageUrl: other.avatarUrl,
                              dot: false,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        other.name,
                                        style: T.t2.copyWith(
                                          fontWeight: isUnread
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (thread.lastMessageAt != null)
                                      Text(
                                        _timeLabel(thread.lastMessageAt!),
                                        style: T.caption.copyWith(
                                          color: isUnread
                                              ? AppColors.primary
                                              : AppColors.textMuted,
                                          fontWeight: isUnread
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  thread.lastMessage != null
                                      ? (thread.lastSenderId == me.id
                                            ? 'You: ${thread.lastMessage!}'
                                            : thread.lastMessage!)
                                      : 'Tap to view conversation',
                                  style: T.caption.copyWith(
                                    color: isUnread
                                        ? AppColors.textDark
                                        : AppColors.textMuted,
                                    fontWeight: isUnread
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isUnread)
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            )
                          else
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textMuted,
                              size: 18,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _timeLabel(DateTime t) {
    final local = t.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);
    if (diff.inMinutes < 1) return 'Now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${local.day}/${local.month}';
  }
}
