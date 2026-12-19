import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import 'package:pmit_alumni/features/profile/screens/profile_screen.dart';
import 'package:pmit_alumni/features/search/alumni_profile_screen.dart';

class DashboardScreen extends ConsumerWidget {
  final void Function(int) onNavigate;
  const DashboardScreen({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final alumniAsync = ref.watch(alumniListProvider(me.id));

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(alumniListProvider(me.id).future),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
          // ── Gradient header ──────────────────────────────
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFDBEAFE), Color(0xFFF0F4FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                children: [
                  // Top row
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/pmit_logo.png',
                        width: 36,
                        height: 36,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PMIT ALUMNI',
                            style: T.label.copyWith(
                              color: AppColors.goldDark,
                              letterSpacing: 1.5,
                            ),
                          ),
                          Text('Dashboard', style: T.h3),
                        ],
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyProfileScreen(),
                          ),
                        ),
                        child: AvatarWidget(
                          initials: me.initials,
                          color: me.color,
                          size: 40,
                          imageUrl: me.avatarUrl,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Welcome card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Welcome back,', style: T.caption),
                              Text(me.name, style: T.t1),
                              Text(
                                '${me.batch}${me.company != null ? " · ${me.company}" : ""}',
                                style: T.small.copyWith(
                                  color: AppColors.primaryLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.waving_hand_rounded,
                          color: AppColors.gold,
                          size: 28,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Body ─────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Stats
                alumniAsync.when(
                  loading: () => const SizedBox(
                    height: 72,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (all) {
                    final approved = <UserModel>[
                      if (me.isApproved) me,
                      ...all.where((a) => a.isApproved ),
                    ];
                    final companies = approved
                        .map((a) => a.company?.trim())
                        .where((c) => c != null && c.isNotEmpty)
                        .toSet();
                    final batches = approved
                        .map((a) => a.batch.trim())
                        .where((b) => b.isNotEmpty)
                        .toSet();
                    return Row(
                      children: [
                        _StatCard(
                          icon: Icons.people_alt_rounded,
                          value: '${approved.length}',
                          label: 'Alumni',
                        ),
                        const SizedBox(width: 8),
                        _StatCard(
                          icon: Icons.business_rounded,
                          value: '${companies.length}',
                          label: 'Companies',
                        ),
                        const SizedBox(width: 8),
                        _StatCard(
                          icon: Icons.school_rounded,
                          value: '${batches.length}',
                          label: 'Batches',
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Quick actions
                const SectionHeader(title: 'Quick Actions'),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 2.7,
                  children: [
                    _QuickAction(
                      icon: Icons.search_rounded,
                      label: 'Find Alumni',
                      sub: 'Search network',
                      onTap: () => onNavigate(1),
                    ),
                    _QuickAction(
                      icon: Icons.business_rounded,
                      label: 'By Company',
                      sub: 'Browse employers',
                      onTap: () => onNavigate(2),
                    ),
                    _QuickAction(
                      icon: Icons.dynamic_feed_rounded,
                      label: 'Feed',
                      sub: 'Posts & updates',
                      onTap: () => onNavigate(3),
                    ),
                    _QuickAction(
                      icon: Icons.chat_bubble_rounded,
                      label: 'Messages',
                      sub: 'Chat with peers',
                      onTap: () => onNavigate(4),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Batchmates
                SectionHeader(title: 'Your Batchmates (${me.batch})'),
                alumniAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (all) {
                    final batchmates = all
                        .where((a) => a.isApproved && a.batch == me.batch)
                        .take(4)
                        .toList();
                    if (batchmates.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Center(
                          child: Text('No batchmates yet', style: T.small),
                        ),
                      );
                    }
                    return Column(
                      children: batchmates
                          .map(
                            (a) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AlumniProfileScreen(alumni: a),
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.05,
                                        ),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      AvatarWidget(
                                        initials: a.initials,
                                        color: a.color,
                                        size: 44,
                                        imageUrl: a.avatarUrl,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(a.name, style: T.t2),
                                            Text(
                                              a.role ?? '',
                                              style: T.small.copyWith(
                                                color: AppColors.primaryLight,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              a.company ?? '',
                                              style: T.caption,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      BatchPill(batch: a.batch),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ]),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value, label;
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: T.h2.copyWith(color: AppColors.primary, fontSize: 20),
          ),
          Text(label, style: T.caption),
        ],
      ),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label, sub;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: T.t2, overflow: TextOverflow.ellipsis),
                Text(sub, style: T.caption, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
