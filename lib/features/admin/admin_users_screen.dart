import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/toast_utils.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import '../search/alumni_profile_screen.dart';
import 'admin_widgets.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(adminUsersProvider.notifier).loadMore();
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
    final state = ref.watch(adminUsersProvider);

    return SafeArea(
      child: Column(
        children: [
          const AdminHeader(
            title: 'Manage Users',
            icon: Icons.people_rounded,
            subtitle: 'View and remove registered users',
          ),
          // const Divider(height: 1),
          AdminSearchBar(
            controller: _searchCtrl,
            hint: 'Search by name, batch or roll ID…',
            onChanged: (v) => ref.read(adminUsersProvider.notifier).search(v),
          ),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildBody(AdminUsersPaginatedState state) {
    // Initial loading
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Error on first load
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
                    ref.read(adminUsersProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    // Empty state
    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(adminUsersProvider.notifier).refresh(),
        child: ListView(
          children: [
            AdminEmptyState(
              icon: state.query.isEmpty
                  ? Icons.people_outline_rounded
                  : Icons.search_off_rounded,
              color: AppColors.textMuted,
              title: state.query.isEmpty ? 'No Users Yet' : 'No results',
              subtitle: state.query.isEmpty
                  ? 'Registered users will appear here.'
                  : 'No users match "${state.query}".',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(adminUsersProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scrollCtrl,
        padding: const EdgeInsets.all(16),
        itemCount: state.items.length + 1, // +1 for footer
        itemBuilder: (_, i) {
          if (i == state.items.length) {
            // Footer: spinner while loading more, end label when done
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
                    '• ${state.items.length} users loaded •',
                    style: T.caption,
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _UserTile(user: state.items[i]),
          );
        },
      ),
    );
  }
}

// ── User tile ─────────────────────────────────────────────────────

class _UserTile extends ConsumerStatefulWidget {
  final UserModel user;
  const _UserTile({required this.user});
  @override
  ConsumerState<_UserTile> createState() => _UserTileState();
}

class _UserTileState extends ConsumerState<_UserTile> {
  bool _deleting = false;

  Future<void> _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.red,
              size: 26,
            ),
            const SizedBox(width: 8),
            const Text('Delete User'),
          ],
        ),
        content: RichText(
          text: TextSpan(
            style: T.b2.copyWith(color: AppColors.textDark),
            children: [
              const TextSpan(text: 'Are you sure you want to delete '),
              TextSpan(
                text: widget.user.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const TextSpan(
                text:
                    '? This will also delete all their posts. This action cannot be undone.',
              ),
            ],
          ),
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
      await ref.read(userRepoProvider).deleteUser(widget.user.id);
      // Optimistically remove from list — no need to re-fetch
      ref.read(adminUsersProvider.notifier).removeUser(widget.user.id);
      if (mounted) {
        AppToast.success('${widget.user.name} has been removed.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error('Failed to delete user: $e');
        setState(() => _deleting = false);
      }
    } finally {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final Color statusColor;
    final String statusLabel;

    switch (u.status) {
      case 'approved':
        statusColor = Colors.green.shade600;
        statusLabel = 'Approved';
        break;
      case 'pending':
        statusColor = const Color(0xFFF57F17);
        statusLabel = 'Pending';
        break;
      default:
        statusColor = Colors.red.shade600;
        statusLabel = 'Rejected';
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  AlumniProfileScreen(alumni: u, showMessageButton: false),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarWidget(initials: u.initials, color: u.color, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              u.name,
                              style: T.t2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              statusLabel,
                              style: T.caption.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        u.email,
                        style: T.caption,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(children: [BatchPill(batch: u.batch)]),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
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
                    : IconButton(
                        onPressed: _confirmDelete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.red,
                          size: 22,
                        ),
                        tooltip: 'Delete user',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.red.withValues(alpha: 0.08),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
