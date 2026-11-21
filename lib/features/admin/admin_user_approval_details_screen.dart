import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/toast_utils.dart';
import '../../core/utils/utils.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import 'admin_widgets.dart';

/// Dedicated screen for Administrators to view complete registration
/// information and approve or reject a user.
class AdminUserApprovalDetailsScreen extends ConsumerStatefulWidget {
  final UserModel user;

  const AdminUserApprovalDetailsScreen({
    super.key,
    required this.user,
  });

  @override
  ConsumerState<AdminUserApprovalDetailsScreen> createState() =>
      _AdminUserApprovalDetailsScreenState();
}

class _AdminUserApprovalDetailsScreenState
    extends ConsumerState<AdminUserApprovalDetailsScreen> {
  bool _loading = false;

  Future<void> _act(UserModel u, bool approve) async {
    // Show confirmation dialog before making a decision
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              approve ? Icons.check_circle_outline_rounded : Icons.cancel_outlined,
              color: approve ? Colors.green.shade600 : Colors.red.shade600,
              size: 24,
            ),
            const SizedBox(width: 8),
            Text(approve ? 'Approve Registration' : 'Reject Registration'),
          ],
        ),
        content: Text(
          approve
              ? 'Are you sure you want to approve ${u.name}? They will be granted full access to the alumni platform.'
              : 'Are you sure you want to reject ${u.name}\'s registration request?',
          style: T.b2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: T.b2.copyWith(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: approve ? Colors.green.shade600 : Colors.red.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: Text(approve ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _loading = true);
    try {
      final repo = ref.read(userRepoProvider);
      if (approve) {
        await repo.approveUser(u.id);
      } else {
        await repo.rejectUser(u.id);
      }

      // Invalidate pending and paginated users providers
      ref.invalidate(pendingUsersProvider);
      ref.invalidate(adminUsersProvider);

      if (mounted) {
        AppToast.success(
          approve
              ? '${u.name} approved successfully!'
              : '${u.name} has been rejected.',
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        AppToast.error('Failed to process request: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch real-time user state if available
    final liveUserAsync = ref.watch(userStreamByIdProvider(widget.user.id));
    final u = liveUserAsync.value ?? widget.user;
    final parsed = u.rollId != null ? RollIdUtils.parse(u.rollId!) : null;

    return Scaffold(
      backgroundColor: AppColors.surface,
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
        title: Text('Registration Request', style: T.h3),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: _buildStatusPill(u.status)),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: liveUserAsync.when(
        loading: () => _buildContent(u, parsed),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
                const SizedBox(height: 12),
                Text('Error loading user data: $e', style: T.small),
              ],
            ),
          ),
        ),
        data: (liveUser) {
          final user = liveUser ?? u;
          return _buildContent(user, user.rollId != null ? RollIdUtils.parse(user.rollId!) : null);
        },
      ),
      bottomNavigationBar: _buildBottomActions(u),
    );
  }

  Widget _buildContent(UserModel u, ParsedRollId? parsed) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Status Banner ──
          _buildStatusBanner(u.status),
          const SizedBox(height: 16),

          // ── Applicant Summary Card ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                AvatarWidget(
                  initials: u.initials,
                  color: u.color,
                  size: 64,
                  imageUrl: u.avatarUrl,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.name, style: T.h3),
                      const SizedBox(height: 4),
                      Text(u.email, style: T.caption),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          BatchPill(batch: u.batch),
                          if (u.rollId != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                u.rollId!,
                                style: T.caption.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Academic Information Card ──
          _SectionCard(
            icon: Icons.school_rounded,
            title: 'Academic Information',
            children: [
              _DetailRow(label: 'Batch', value: u.batch),
              _DetailRow(
                label: 'Program',
                value: 'Professional Masters in Information Technology (PMIT)',
              ),
              _DetailRow(
                label: 'Institution',
                value: 'Department of CSE, Jahangirnagar University',
              ),
              _DetailRow(
                label: 'Roll ID',
                value: u.rollId ?? 'Not provided',
              ),
              if (parsed != null) ...[
                _DetailRow(label: 'Session', value: parsed.session),
                _DetailRow(label: 'Academic Year', value: parsed.year),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // ── Contact Details Card ──
          _SectionCard(
            icon: Icons.contact_mail_rounded,
            title: 'Contact Information',
            children: [
              _DetailRow(label: 'Email Address', value: u.email),
              _DetailRow(
                label: 'Mobile Phone',
                value: (u.mobile != null && u.mobile!.isNotEmpty)
                    ? u.mobile!
                    : 'Not provided',
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Professional Information Card ──
          _SectionCard(
            icon: Icons.business_center_rounded,
            title: 'Professional Information',
            children: [
              _DetailRow(
                label: 'Current Company',
                value: (u.company != null && u.company!.isNotEmpty)
                    ? u.company!
                    : 'Not provided',
              ),
              _DetailRow(
                label: 'Job Title / Role',
                value: (u.role != null && u.role!.isNotEmpty)
                    ? u.role!
                    : 'Not provided',
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Additional Registration Info ──
          _SectionCard(
            icon: Icons.info_outline_rounded,
            title: 'Registration & Account Info',
            children: [
              _DetailRow(
                label: 'Application Date',
                value: formatJoinDate(u.createdAt),
              ),
              _DetailRow(
                label: 'Current Status',
                value: u.status.toUpperCase(),
                highlightColor: _statusColor(u.status),
              ),
              if (u.bio != null && u.bio!.trim().isNotEmpty)
                _DetailRow(label: 'Bio', value: u.bio!),
              if (u.skills.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Skills',
                        style: T.caption.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: u.skills
                            .map((s) => SkillChip(label: s))
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(String status) {
    switch (status) {
      case 'pending':
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFFD54F)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.hourglass_top_rounded,
                color: Color(0xFFF57F17),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending Review',
                      style: T.t2.copyWith(color: const Color(0xFFF57F17)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Review the submitted information below before approving or rejecting.',
                      style: T.caption.copyWith(color: const Color(0xFF795548)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case 'approved':
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: Colors.green.shade700,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This user account is currently approved.',
                  style: T.b2.copyWith(color: Colors.green.shade800),
                ),
              ),
            ],
          ),
        );
      default:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.cancel_rounded,
                color: Colors.red.shade700,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This user account is currently rejected.',
                  style: T.b2.copyWith(color: Colors.red.shade800),
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildStatusPill(String status) {
    final color = _statusColor(status);
    final label = status[0].toUpperCase() + status.substring(1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: T.caption.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return Colors.green.shade700;
      case 'pending':
        return const Color(0xFFF57F17);
      default:
        return Colors.red.shade700;
    }
  }

  Widget? _buildBottomActions(UserModel u) {
    if (!u.isPending) return null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.borderLight)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: _loading
            ? const SizedBox(
                height: 48,
                child: Center(child: CircularProgressIndicator()),
              )
            : Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _act(u, false),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade300, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _act(u, true),
                      icon: const Icon(Icons.check_rounded, size: 20),
                      label: const Text('Approve'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(title, style: T.t2),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: T.caption.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: T.b2.copyWith(
                color: highlightColor ?? AppColors.textDark,
                fontWeight: highlightColor != null ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
