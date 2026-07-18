import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import 'admin_widgets.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<UserModel> _filter(List<UserModel> users) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return users;
    return users.where((u) {
      return u.name.toLowerCase().contains(q) ||
          u.batch.toLowerCase().contains(q) ||
          (u.rollId?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(allGeneralUsersProvider);

    return SafeArea(
      child: Column(children: [
        const AdminHeader(
          title: 'Manage Users',
          icon: Icons.people_rounded,
          subtitle: 'View and remove registered users',
        ),
        const Divider(height: 1),
        AdminSearchBar(
          controller: _searchCtrl,
          hint: 'Search by name, batch or roll ID…',
          onChanged: (v) => setState(() => _query = v),
        ),
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e', style: T.small)),
            data: (users) {
              final filtered = _filter(users);
              if (users.isEmpty) {
                return const AdminEmptyState(
                  icon: Icons.people_outline_rounded,
                  color: AppColors.textMuted,
                  title: 'No Users Yet',
                  subtitle: 'Registered users will appear here.',
                );
              }
              if (filtered.isEmpty) {
                return AdminEmptyState(
                  icon: Icons.search_off_rounded,
                  color: AppColors.textMuted,
                  title: 'No results',
                  subtitle: 'No users match "$_query".',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _UserTile(user: filtered[i]),
              );
            },
          ),
        ),
      ]),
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
        title: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 26),
          const SizedBox(width: 8),
          const Text('Delete User'),
        ]),
        content: RichText(
          text: TextSpan(
            style: T.b2.copyWith(color: AppColors.textDark),
            children: [
              const TextSpan(text: 'Are you sure you want to delete '),
              TextSpan(text: widget.user.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const TextSpan(
                  text: '? This will also delete all their posts. This action cannot be undone.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: T.b2.copyWith(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
      ref.invalidate(allGeneralUsersProvider);
      ref.invalidate(pendingUsersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${widget.user.name} has been removed.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        setState(() => _deleting = false);
      }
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
        boxShadow: [BoxShadow(
            color: AppColors.primary.withOpacity(0.04),
            blurRadius: 6, offset: const Offset(0, 1))],
      ),
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AvatarWidget(initials: u.initials, color: u.color, size: 46),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(u.name, style: T.t2, overflow: TextOverflow.ellipsis)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(statusLabel,
                  style: T.caption.copyWith(color: statusColor, fontWeight: FontWeight.w600)),
            ),
          ]),
          const SizedBox(height: 2),
          Text(u.email, style: T.caption, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Row(children: [
            BatchPill(batch: u.batch),
            if (u.rollId != null) ...[
              const SizedBox(width: 6),
              Text(u.rollId!, style: T.caption.copyWith(color: AppColors.primary)),
            ],
            const Spacer(),
            Text('Joined ${formatJoinDate(u.createdAt)}', style: T.caption),
          ]),
        ])),
        const SizedBox(width: 8),
        _deleting
            ? const SizedBox(width: 36, height: 36,
                child: Center(child: SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))))
            : IconButton(
                onPressed: _confirmDelete,
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 22),
                tooltip: 'Delete user',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.red.withOpacity(0.08),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
      ]),
    );
  }
}
