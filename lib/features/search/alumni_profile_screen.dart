import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/utils.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import '../admin/admin_widgets.dart';
import '../chat/screens/chat_screen.dart';

/// Dedicated User Profile Details Screen.
/// Displays complete profile and academic details for a user.
class AlumniProfileScreen extends ConsumerWidget {
  final UserModel? alumni;
  final String? userId;
  final bool showMessageButton;

  const AlumniProfileScreen({
    super.key,
    this.alumni,
    this.userId,
    this.showMessageButton = true,
  }) : assert(
          alumni != null || userId != null,
          'Either alumni or userId must be provided',
        );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final targetId = userId ?? alumni!.id;
    final liveUserAsync = ref.watch(userStreamByIdProvider(targetId));

    // Fallback to initially provided alumni model if stream is loading
    final user = liveUserAsync.value ?? alumni;

    if (user == null) {
      return liveUserAsync.when(
        loading: () => Scaffold(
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
            title: Text('User Profile', style: T.h3),
          ),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Scaffold(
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
            title: Text('User Profile', style: T.h3),
          ),
          body: Center(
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
                  Text('Failed to load profile: $e', style: T.small),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => ref.invalidate(userStreamByIdProvider(targetId)),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (_) => Scaffold(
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
            title: Text('User Profile', style: T.h3),
          ),
          body: const Center(
            child: Text('User profile not found.'),
          ),
        ),
      );
    }

    final parsed = user.rollId != null ? RollIdUtils.parse(user.rollId!) : null;
    final isSelf = me != null && user.id == me.id;
    final isAdmin = me != null && me.isAdmin;

    // Non-approved users must not be shown on the alumni side (only admins or self)
    if (!user.isApproved && !isSelf && !isAdmin) {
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
          title: Text('User Profile', style: T.h3),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_off_rounded,
                  color: AppColors.textMuted,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text('Profile Unavailable', style: T.t1),
                const SizedBox(height: 4),
                Text(
                  'This user account is not approved yet.',
                  style: T.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: CustomScrollView(
        slivers: [
          // ── App Bar Header with Gradient ─────────────────────────
          SliverAppBar(
            expandedHeight: 240,
            pinned: true,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back_ios_rounded,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFDBEAFE), Color(0xFFEFF6FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 28),
                      AvatarWidget(
                        initials: user.initials,
                        color: user.color,
                        size: 80,
                        imageUrl: user.avatarUrl,
                      ),
                      const SizedBox(height: 10),
                      Text(user.name, style: T.h2),
                      if (user.role != null && user.role!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          user.company != null && user.company!.isNotEmpty
                              ? '${user.role!} at ${user.company!}'
                              : user.role!,
                          style: T.b2.copyWith(color: AppColors.primaryLight),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          BatchPill(batch: user.batch),
                          if (user.isAdmin) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Admin',
                                style: T.caption.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── Detailed Profile Information ─────────────────────────
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Academic Information Card ──
                _CardSection(
                  icon: Icons.school_rounded,
                  title: 'Academic Information',
                  children: [
                    _InfoRow(label: 'Batch', value: user.batch),
                    _InfoRow(
                      label: 'Program',
                      value: 'Professional Masters in Information Technology (PMIT)',
                    ),
                    _InfoRow(
                      label: 'Institution',
                      value: 'Department of CSE, Jahangirnagar University',
                    ),
                    if (user.rollId != null && user.rollId!.isNotEmpty)
                      _InfoRow(label: 'Roll ID', value: user.rollId!),
                    if (parsed != null) ...[
                      _InfoRow(label: 'Session', value: parsed.session),
                      _InfoRow(label: 'Academic Year', value: parsed.year),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // ── Professional Information Card ──
                if ((user.company != null && user.company!.isNotEmpty) ||
                    (user.role != null && user.role!.isNotEmpty)) ...[
                  _CardSection(
                    icon: Icons.work_rounded,
                    title: 'Professional Details',
                    children: [
                      if (user.role != null && user.role!.isNotEmpty)
                        _InfoRow(label: 'Job Title / Designation', value: user.role!),
                      if (user.company != null && user.company!.isNotEmpty)
                        _InfoRow(label: 'Company / Organization', value: user.company!),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                // ── Contact Information Card ──
                _CardSection(
                  icon: Icons.contact_phone_rounded,
                  title: 'Contact Information',
                  children: [
                    _InfoRow(label: 'Email Address', value: user.email),
                    _InfoRow(
                      label: 'Mobile Phone',
                      value: (user.mobile != null && user.mobile!.isNotEmpty)
                          ? user.mobile!
                          : 'Not available',
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ── Bio Card ──
                if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                  _CardSection(
                    icon: Icons.article_rounded,
                    title: 'About / Bio',
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          user.bio!.trim(),
                          style: T.b2.copyWith(color: AppColors.textDark, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                // ── Skills Card ──
                if (user.skills.isNotEmpty) ...[
                  _CardSection(
                    icon: Icons.code_rounded,
                    title: 'Skills & Expertise',
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: user.skills
                            .map((s) => SkillChip(label: s))
                            .toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                // ── Account Information Card ──
                _CardSection(
                  icon: Icons.verified_user_rounded,
                  title: 'Account Details',
                  children: [
                    _InfoRow(
                      label: 'Account Status',
                      value: user.status.toUpperCase(),
                      highlightColor: user.isApproved
                          ? Colors.green.shade700
                          : (user.isPending ? const Color(0xFFF57F17) : Colors.red.shade700),
                    ),
                    _InfoRow(
                      label: 'Member Since',
                      value: formatJoinDate(user.createdAt),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ── Send Message Action ──
                if (!isSelf && me != null && showMessageButton) ...[
                  AppButton(
                    label: 'Send Message',
                    icon: Icons.chat_bubble_rounded,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(other: user, me: me),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Convenience alias for clarity across the codebase.
typedef UserProfileDetailsScreen = AlumniProfileScreen;

// ── Private Card Section Helper ────────────────────────────────────

class _CardSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _CardSection({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _InfoRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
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
