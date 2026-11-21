import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import 'admin_user_approval_details_screen.dart';
import 'admin_widgets.dart';

class AdminPendingScreen extends ConsumerStatefulWidget {
  const AdminPendingScreen({super.key});
  @override
  ConsumerState<AdminPendingScreen> createState() => _AdminPendingScreenState();
}

class _AdminPendingScreenState extends ConsumerState<AdminPendingScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          const AdminHeader(
            title: 'Pending Approvals',
            icon: Icons.pending_actions_rounded,
            subtitle: 'Review and approve new user registrations',
          ),
          // const Divider(height: 1),
          AdminSearchBar(
            controller: _searchCtrl,
            hint: 'Search by name, batch or roll ID…',
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          Expanded(
            child: _query.isEmpty
                ? _StreamBody(query: _query)
                : _SearchBody(query: _query),
          ),
        ],
      ),
    );
  }
}

// ── Stream body (no query — real-time updates) ────────────────────

class _StreamBody extends ConsumerWidget {
  final String query;
  const _StreamBody({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingAsync = ref.watch(pendingUsersProvider);
    return pendingAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e', style: T.small)),
      data: (users) => users.isEmpty
          ? RefreshIndicator(
              onRefresh: () async => ref.invalidate(pendingUsersProvider),
              child: ListView(
                children: const [
                  AdminEmptyState(
                    icon: Icons.check_circle_outline_rounded,
                    color: Colors.green,
                    title: 'All caught up!',
                    subtitle: 'No pending registrations at the moment.',
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(pendingUsersProvider),
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: users.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _PendingUserCard(user: users[i]),
              ),
            ),
    );
  }
}

// ── Search body (query active — one-time server-side fetch) ───────

class _SearchBody extends ConsumerWidget {
  final String query;
  const _SearchBody({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchAsync = ref.watch(pendingSearchProvider(query));
    return searchAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e', style: T.small)),
      data: (users) => users.isEmpty
          ? AdminEmptyState(
              icon: Icons.search_off_rounded,
              color: AppColors.textMuted,
              title: 'No results',
              subtitle: 'No pending users match "$query".',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: users.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _PendingUserCard(user: users[i]),
            ),
    );
  }
}

// ── Pending user card ──────────────────────────────────────────────

class _PendingUserCard extends ConsumerStatefulWidget {
  final UserModel user;
  const _PendingUserCard({required this.user});
  @override
  ConsumerState<_PendingUserCard> createState() => _PendingUserCardState();
}

class _PendingUserCardState extends ConsumerState<_PendingUserCard> {
  bool _loading = false;

  Future<void> _act(bool approve) async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(userRepoProvider);
      if (approve) {
        await repo.approveUser(widget.user.id);
      } else {
        await repo.rejectUser(widget.user.id);
      }
      // Stream auto-refreshes; also trigger refresh on the paginated users list
      ref.invalidate(pendingUsersProvider);
      if (mounted) {
        AppToast.success(
          approve
              ? '${widget.user.name} approved successfully!'
              : '${widget.user.name} has been rejected.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error('Error: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD54F), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AdminUserApprovalDetailsScreen(user: u),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AvatarWidget(initials: u.initials, color: u.color, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(u.name, style: T.t1),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textMuted,
                                size: 20,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(u.email, style: T.caption),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              BatchPill(batch: u.batch),
                              if (u.rollId != null) ...[
                                const SizedBox(width: 6),
                                _StatusChip(
                                  label: u.rollId!,
                                  color: AppColors.primary,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Registered: ${formatJoinDate(u.createdAt)}',
                      style: T.caption,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFFFD54F)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.hourglass_top_rounded,
                            size: 12,
                            color: Color(0xFFF57F17),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Pending',
                            style: T.caption.copyWith(
                              color: const Color(0xFFF57F17),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _act(false),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                            side: BorderSide(color: Colors.red.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _act(true),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: T.caption.copyWith(color: color, fontWeight: FontWeight.w600),
    ),
  );
}
