import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/models/post_model.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import 'admin_widgets.dart';
import '../../core/utils/toast_utils.dart';

class AdminFeedScreen extends ConsumerStatefulWidget {
  const AdminFeedScreen({super.key});
  @override
  ConsumerState<AdminFeedScreen> createState() => _AdminFeedScreenState();
}

class _AdminFeedScreenState extends ConsumerState<AdminFeedScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    final pos = _scrollCtrl.position;
    final me = ref.read(meProvider);
    if (me == null) return;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(adminFeedProvider(me.id).notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final state = ref.watch(adminFeedProvider(me.id));

    return SafeArea(
      child: Column(
        children: [
          const AdminHeader(
            title: 'Feed Moderation',
            icon: Icons.dynamic_feed_rounded,
            subtitle: 'Review and remove any post from the feed',
          ),
          const Divider(height: 1),
          AdminSearchBar(
            controller: _searchCtrl,
            hint: 'Search by author name or batch…',
            onChanged: (v) =>
                ref.read(adminFeedProvider(me.id).notifier).search(v),
          ),
          Expanded(child: _buildBody(me, state)),
        ],
      ),
    );
  }

  Widget _buildBody(UserModel me, FeedPaginatedState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.red,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                'Error: ${state.error}',
                style: T.small,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () =>
                    ref.read(adminFeedProvider(me.id).notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(adminFeedProvider(me.id).notifier).refresh(),
        child: ListView(
          children: [
            AdminEmptyState(
              icon: state.query.isEmpty
                  ? Icons.dynamic_feed_outlined
                  : Icons.search_off_rounded,
              color: AppColors.textMuted,
              title: state.query.isEmpty ? 'No Posts' : 'No results',
              subtitle: state.query.isEmpty
                  ? 'No posts in the feed yet.'
                  : 'No posts match "${state.query}".',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(adminFeedProvider(me.id).notifier).refresh(),
      child: ListView.builder(
        controller: _scrollCtrl,
        padding: const EdgeInsets.all(14),
        itemCount: state.items.length + 1, // +1 for footer
        itemBuilder: (_, i) {
          if (i == state.items.length) {
            if (state.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            if (!state.hasMore && state.items.isNotEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    '• ${state.items.length} posts loaded •',
                    style: T.caption,
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _AdminPostCard(post: state.items[i], me: me),
          );
        },
      ),
    );
  }
}

// ── Admin Post Card ───────────────────────────────────────────────

class _AdminPostCard extends ConsumerStatefulWidget {
  final PostModel post;
  final UserModel me;
  const _AdminPostCard({required this.post, required this.me});
  @override
  ConsumerState<_AdminPostCard> createState() => _AdminPostCardState();
}

class _AdminPostCardState extends ConsumerState<_AdminPostCard> {
  bool _deleting = false;

  Future<void> _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(
              Icons.delete_forever_rounded,
              color: Colors.red,
              size: 26,
            ),
            const SizedBox(width: 8),
            const Text('Delete Post'),
          ],
        ),
        content: const Text(
          'Are you sure you want to permanently delete this post? '
          'All likes and comments will also be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: T.b2.copyWith(color: AppColors.textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(postRepoProvider).deletePost(widget.post.id);
      // Optimistically remove from list
      ref
          .read(adminFeedProvider(widget.me.id).notifier)
          .removePost(widget.post.id);
      if (mounted) {
        AppToast.success('Post deleted successfully.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error('Error: $e');
      }
    } finally {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author row + delete button
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarWidget(
                  initials: _initials(post.authorName),
                  color:
                      AppColors.avatarColors[post.authorColorIndex %
                          AppColors.avatarColors.length],
                  size: 42,
                  imageUrl: post.authorAvatarUrl,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.authorName,
                        style: T.t2.copyWith(color: AppColors.primary),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          BatchPill(batch: post.authorBatch),
                          const SizedBox(width: 6),
                          Text(
                            timeago.format(post.createdAt),
                            style: T.caption,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _deleting
                    ? const SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    : Tooltip(
                        message: 'Delete this post',
                        child: IconButton(
                          onPressed: _confirmDelete,
                          icon: const Icon(
                            Icons.delete_forever_rounded,
                            color: Colors.red,
                            size: 22,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.red.withValues(alpha: 0.08),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.all(8),
                          ),
                        ),
                      ),
              ],
            ),
          ),

          // Content
          if (post.content != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(post.content!, style: T.b1),
            ),

          // Image
          if (post.imageUrl != null)
            CachedNetworkImage(
              imageUrl: post.imageUrl!,
              width: double.infinity,
              height: 200,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                height: 200,
                color: AppColors.primaryTint,
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),

          // Stats row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(
              children: [
                const Icon(
                  Icons.favorite_rounded,
                  size: 16,
                  color: AppColors.like,
                ),
                const SizedBox(width: 4),
                Text('${post.likeCount}', style: T.caption),
                const SizedBox(width: 14),
                const Icon(
                  Icons.chat_bubble_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 4),
                Text('${post.commentCount}', style: T.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final p = name.trim().split(' ');
    return p.length >= 2
        ? '${p[0][0]}${p[1][0]}'.toUpperCase()
        : name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }
}
