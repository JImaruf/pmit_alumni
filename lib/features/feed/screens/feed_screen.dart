import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/data/models/post_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/features/search/alumni_profile_screen.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:pmit_alumni/core/utils/toast_utils.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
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
      ref.read(feedProvider(me.id).notifier).loadMore();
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
    final me = ref.watch(meProvider)!;
    final state = ref.watch(feedProvider(me.id));

    return SafeArea(
      child: Column(
        children: [
          // Header
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/pmit_logo.png',
                  width: 30,
                  height: 30,
                ),
                const SizedBox(width: 10),
                Text('Feed', style: T.h3),
                const Spacer(),
                // New post button
                GestureDetector(
                  onTap: () => _showCreatePost(context, ref, me),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryLight],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text('Post', style: T.t2.copyWith(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          AppSearchBar(
            controller: _searchCtrl,
            hint: 'Search posts by id,name,batch..',
            onChanged: (v) => ref.read(feedProvider(me.id).notifier).search(v),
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
                    ref.read(feedProvider(me.id).notifier).refresh(),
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
        onRefresh: () => ref.read(feedProvider(me.id).notifier).refresh(),
        child: ListView(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 80),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      state.query.isEmpty
                          ? Icons.dynamic_feed_rounded
                          : Icons.search_off_rounded,
                      color: AppColors.textMuted,
                      size: 52,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      state.query.isEmpty
                          ? 'No posts yet. Share something!'
                          : 'No posts match "${state.query}".',
                      style: T.small,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(feedProvider(me.id).notifier).refresh(),
      child: ListView.separated(
        controller: _scrollCtrl,
        padding: const EdgeInsets.all(14),
        itemCount: state.items.length + 1, // +1 for footer
        separatorBuilder: (_, i) => i == state.items.length
            ? const SizedBox.shrink()
            : const SizedBox(height: 12),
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
          return PostCard(post: state.items[i], me: me);
        },
      ),
    );
  }

  void _showCreatePost(BuildContext context, WidgetRef ref, UserModel me) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CreatePostSheet(me: me, ref: ref),
    );
  }
}

// ── Create Post Bottom Sheet ──────────────────────────────────────

class _CreatePostSheet extends StatefulWidget {
  final UserModel me;
  final WidgetRef ref;
  const _CreatePostSheet({required this.me, required this.ref});

  @override
  State<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<_CreatePostSheet> {
  final _ctrl = TextEditingController();
  File? _image;
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (picked != null) setState(() => _image = File(picked.path));
  }

  Future<void> _submit() async {
    if (_ctrl.text.trim().isEmpty && _image == null) {
      AppToast.error('Write something or add an image.');
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.ref
          .read(postRepoProvider)
          .createPost(
            author: widget.me,
            content: _ctrl.text.trim().isEmpty ? null : _ctrl.text.trim(),
            imageFile: _image,
          );
      widget.ref.read(feedProvider(widget.me.id).notifier).refresh();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        AppToast.error('Failed: $e');
      }
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Row(
              children: [
                AvatarWidget(
                  initials: widget.me.initials,
                  color: widget.me.color,
                  size: 40,
                  imageUrl: widget.me.avatarUrl,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.me.name, style: T.t2),
                      Text(widget.me.batch, style: T.caption),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              maxLines: 5,
              minLines: 3,
              style: T.b1.copyWith(color: AppColors.textDark),
              decoration: InputDecoration(
                hintText: "What's on your mind?",
                hintStyle: T.b2.copyWith(color: AppColors.textHint),
                filled: true,
                fillColor: AppColors.inputFill,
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
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
            if (_image != null) ...[
              const SizedBox(height: 10),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      _image!,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: GestureDetector(
                      onTap: () => setState(() => _image = null),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.image_rounded, size: 18),
                  label: const Text('Photo'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: AppButton(
                    label: 'Post',
                    onPressed: _submit,
                    loading: _loading,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  }
}

// ── Post Card ─────────────────────────────────────────────────────

class PostCard extends ConsumerWidget {
  final PostModel post;
  final UserModel me;
  const PostCard({super.key, required this.post, required this.me});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          // Author row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _goToAuthor(context, ref),
                  child: AvatarWidget(
                    initials: _initials(post.authorName),
                    color:
                        AppColors.avatarColors[post.authorColorIndex %
                            AppColors.avatarColors.length],
                    size: 44,
                    imageUrl: post.authorAvatarUrl,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _goToAuthor(context, ref),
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
              height: 220,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                height: 220,
                color: AppColors.primaryTint,
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),

          // Action bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                // Like
                _ActionBtn(
                  icon: post.isLikedByMe
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: post.isLikedByMe
                      ? AppColors.like
                      : AppColors.textMuted,
                  label: '${post.likeCount}',
                  onTap: () async {
                    // Optimistic UI update instantly
                    ref
                        .read(feedProvider(me.id).notifier)
                        .toggleLikeOptimistically(post.id);
                    try {
                      await ref
                          .read(postRepoProvider)
                          .toggleLike(
                            postId: post.id,
                            userId: me.id,
                            isLiked: post.isLikedByMe,
                          );
                    } catch (_) {
                      // Revert if it fails
                      ref
                          .read(feedProvider(me.id).notifier)
                          .toggleLikeOptimistically(post.id);
                    }
                  },
                  onLabelTap: post.likeCount > 0
                      ? () => _showLikers(context, ref)
                      : null,
                ),
                const SizedBox(width: 4),
                // Comment
                _ActionBtn(
                  icon: Icons.chat_bubble_outline_rounded,
                  color: AppColors.textMuted,
                  label: '${post.commentCount}',
                  onTap: () => _showComments(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _goToAuthor(BuildContext context, WidgetRef ref) async {
    // Fetch author profile from repo
    final users = await ref.read(userRepoProvider).fetchAll();
    final author = users.cast<UserModel?>().firstWhere(
      (u) => u!.id == post.authorId,
      orElse: () => null,
    );
    if (author != null && context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AlumniProfileScreen(alumni: author)),
      );
    }
  }

  void _showLikers(BuildContext context, WidgetRef ref) async {
    final likers = await ref.read(postRepoProvider).fetchLikers(post.id);
    if (!context.mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _LikersSheet(likers: likers, ref: ref),
    );
  }

  void _showComments(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CommentsSheet(post: post, me: me, ref: ref),
    );
  }

  String _initials(String name) {
    final p = name.trim().split(' ');
    return p.length >= 2
        ? '${p[0][0]}${p[1][0]}'.toUpperCase()
        : name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onLabelTap;
  const _ActionBtn({
    required this.icon,
    required this.color,
    required this.label,
    this.onTap,
    this.onLabelTap,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        icon: Icon(icon, color: color, size: 22),
        onPressed: onTap,
      ),
      GestureDetector(
        onTap: onLabelTap,
        child: Text(
          label,
          style: T.small.copyWith(
            color: onLabelTap != null
                ? AppColors.primaryLight
                : AppColors.textMuted,
            decoration: onLabelTap != null ? TextDecoration.underline : null,
          ),
        ),
      ),
    ],
  );
}

// ── Likers Sheet ──────────────────────────────────────────────────

class _LikersSheet extends StatelessWidget {
  final List<Map<String, dynamic>> likers;
  final WidgetRef ref;
  const _LikersSheet({required this.likers, required this.ref});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        Row(
          children: [
            Text('Liked by', style: T.h3),
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
            ),
          ],
        ),
        const Divider(),
        ...likers.map((l) {
          final p = l['profiles'] as Map<String, dynamic>? ?? {};
          final name = (p['name'] as String?) ?? 'Unknown';
          final batch = (p['batch'] as String?) ?? '';
          final avatar = p['avatar_url'] as String?;
          final ci = (p['color_index'] as int?) ?? 3;
          final uid = p['id'] as String? ?? '';
          final initials = name.split(' ').length >= 2
              ? '${name.split(' ')[0][0]}${name.split(' ')[1][0]}'.toUpperCase()
              : name.substring(0, name.length.clamp(0, 2)).toUpperCase();
          return ListTile(
            leading: AvatarWidget(
              initials: initials,
              color: AppColors.avatarColors[ci % AppColors.avatarColors.length],
              size: 40,
              imageUrl: avatar,
            ),
            title: GestureDetector(
              onTap: () async {
                Navigator.pop(context);
                final users = await ref.read(userRepoProvider).fetchAll();
                final user = users.cast<UserModel?>().firstWhere(
                  (u) => u!.id == uid,
                  orElse: () => null,
                );
                if (user != null && context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AlumniProfileScreen(alumni: user),
                    ),
                  );
                }
              },
              child: Text(name, style: T.t2.copyWith(color: AppColors.primary)),
            ),
            subtitle: Text(batch, style: T.caption),
          );
        }),
      ],
    ),
  ),
);
}

// ── Comments Sheet ────────────────────────────────────────────────

class _CommentsSheet extends StatefulWidget {
  final PostModel post;
  final UserModel me;
  final WidgetRef ref;
  const _CommentsSheet({
    required this.post,
    required this.me,
    required this.ref,
  });

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _ctrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_ctrl.text.trim().isEmpty) return;
    final text = _ctrl.text.trim();
    _ctrl.clear();
    setState(() => _sending = true);
    try {
      await widget.ref
          .read(postRepoProvider)
          .addComment(postId: widget.post.id, author: widget.me, content: text);
      widget.ref
          .read(feedProvider(widget.me.id).notifier)
          .incrementCommentCountOptimistically(widget.post.id);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final commentsAsync = widget.ref.watch(commentsProvider(widget.post.id));
    final mediaQuery = MediaQuery.of(context);
    final viewInsetsBottom = mediaQuery.viewInsets.bottom;
    final topPadding = mediaQuery.padding.top;
    final screenHeight = mediaQuery.size.height;
    final availableHeight = screenHeight - viewInsetsBottom - topPadding;
    final sheetHeight = (screenHeight * 0.75).clamp(
      200.0,
      availableHeight > 200.0 ? availableHeight : 200.0,
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: viewInsetsBottom,
      ),
      child: Container(
        height: sheetHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Comments', style: T.h3),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: commentsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (comments) => comments.isEmpty
                    ? Center(
                        child: Text(
                          'No comments yet. Be the first!',
                          style: T.small,
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: comments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final c = comments[i];
                          final initials = c.authorName.split(' ').length >= 2
                              ? '${c.authorName.split(' ')[0][0]}${c.authorName.split(' ')[1][0]}'
                                    .toUpperCase()
                              : c.authorName
                                    .substring(
                                      0,
                                      c.authorName.length.clamp(0, 2),
                                    )
                                    .toUpperCase();
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  Navigator.pop(context);
                                  final users = await widget.ref
                                      .read(userRepoProvider)
                                      .fetchAll();
                                  final user = users
                                      .cast<UserModel?>()
                                      .firstWhere(
                                        (u) => u!.id == c.authorId,
                                        orElse: () => null,
                                      );
                                  if (user != null && context.mounted) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AlumniProfileScreen(alumni: user),
                                      ),
                                    );
                                  }
                                },
                                child: AvatarWidget(
                                  initials: initials,
                                  color:
                                      AppColors.avatarColors[c
                                              .authorColorIndex %
                                          AppColors.avatarColors.length],
                                  size: 36,
                                  imageUrl: c.authorAvatarUrl,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.inputFill,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          GestureDetector(
                                            onTap: () async {
                                              Navigator.pop(context);
                                              final users = await widget.ref
                                                  .read(userRepoProvider)
                                                  .fetchAll();
                                              final user = users
                                                  .cast<UserModel?>()
                                                  .firstWhere(
                                                    (u) => u!.id == c.authorId,
                                                    orElse: () => null,
                                                  );
                                              if (user != null &&
                                                  context.mounted) {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        AlumniProfileScreen(
                                                          alumni: user,
                                                        ),
                                                  ),
                                                );
                                              }
                                            },
                                            child: Text(
                                              c.authorName,
                                              style: T.t2.copyWith(
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          BatchPill(batch: c.authorBatch),
                                          const Spacer(),
                                          Text(
                                            timeago.format(c.createdAt),
                                            style: T.caption,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(c.content, style: T.b2),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ),
            const Divider(height: 1),
            // Comment input
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    AvatarWidget(
                      initials: widget.me.initials,
                      color: widget.me.color,
                      size: 36,
                      imageUrl: widget.me.avatarUrl,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        style: T.b2.copyWith(color: AppColors.textDark),
                        onSubmitted: (_) => _send(),
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Write a comment…',
                          hintStyle: T.b2.copyWith(color: AppColors.textHint),
                          filled: true,
                          fillColor: AppColors.inputFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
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
                      onTap: _send,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.primaryLight],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
