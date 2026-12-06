import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import '../profile/screens/profile_screen.dart';
import '../search/alumni_profile_screen.dart';

class CompaniesScreen extends ConsumerStatefulWidget {
  final void Function(int)? onNavigate;
  const CompaniesScreen({super.key, this.onNavigate});
  @override
  ConsumerState<CompaniesScreen> createState() => _State();
}

class _State extends ConsumerState<CompaniesScreen> {
  final _searchCtrl = TextEditingController();
  String _q = '';
  String? _expanded;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider)!;
    final alumniAsync = ref.watch(alumniListProvider(me.id));

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: AppColors.surface,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Companies', style: T.h3),
                Text('See where PMIT alumni work', style: T.small),
              ],
            ),
          ),
          AppSearchBar(
            controller: _searchCtrl,
            hint: 'Search companies, alumni, or roll ID...',
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          ),

          Expanded(
            child: alumniAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e', style: T.small)),
              data: (alumni) {
                // Include current user so their own company and membership are shown
                final allAlumni = <UserModel>[
                  if (me.isApproved) me,
                  ...alumni.where((a) => a.id != me.id),
                ];

                // Group by company (approved alumni only)
                final Map<String, List<UserModel>> grouped = {};
                for (final a in allAlumni) {
                  if (!a.isApproved || a.company == null || a.company!.trim().isEmpty) continue;
                  grouped.putIfAbsent(a.company!.trim(), () => []).add(a);
                }

                // Filter logic based on query
                List<String> companies = grouped.keys.toList();
                if (_q.isNotEmpty) {
                  companies = companies.where((c) {
                    // match company name
                    if (c.toLowerCase().contains(_q)) return true;
                    // or match any employee name/role/rollId
                    return grouped[c]!.any(
                      (u) =>
                          u.name.toLowerCase().contains(_q) ||
                          (u.role?.toLowerCase().contains(_q) ?? false) ||
                          (u.rollId?.toLowerCase().contains(_q) ?? false),
                    );
                  }).toList();
                }
                companies.sort();

                if (companies.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.refresh(alumniListProvider(me.id)),
                    child: ListView(
                      children: [
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 80),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _q.isEmpty
                                      ? Icons.business_outlined
                                      : Icons.search_off_rounded,
                                  color: AppColors.textMuted,
                                  size: 52,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _q.isEmpty
                                      ? 'No companies listed yet'
                                      : 'No matches found',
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
                  onRefresh: () async => ref.refresh(alumniListProvider(me.id)),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: companies.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final company = companies[i];
                      final members = grouped[company]!;
                      final isOpen =
                          _expanded == company ||
                          _q.isNotEmpty; // auto-expand if searching

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Company header card
                          GestureDetector(
                            onTap: () => setState(
                              () => _expanded = isOpen ? null : company,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isOpen
                                      ? AppColors.primary
                                      : AppColors.border,
                                  width: isOpen ? 1.5 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.06,
                                    ),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryTint,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.business_rounded,
                                      color: AppColors.primary,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(company, style: T.t2),
                                        Text(
                                          '${members.length} alumni',
                                          style: T.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Stacked avatars
                                  SizedBox(
                                    width:
                                        (members.length.clamp(1, 3) * 20.0) +
                                        12,
                                    height: 30,
                                    child: Stack(
                                      children: members
                                          .take(3)
                                          .toList()
                                          .asMap()
                                          .entries
                                          .map(
                                            (e) => Positioned(
                                              left: e.key * 16.0,
                                              child: Container(
                                                decoration: const BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.fromBorderSide(
                                                    BorderSide(
                                                      color: Colors.white,
                                                      width: 2,
                                                    ),
                                                  ),
                                                ),
                                                child: AvatarWidget(
                                                  initials: e.value.initials,
                                                  color: e.value.color,
                                                  size: 26,
                                                  imageUrl: e.value.avatarUrl,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    isOpen
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    color: AppColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Expanded member list
                          if (isOpen)
                            Container(
                              margin: const EdgeInsets.only(left: 10, top: 6),
                              child: Column(
                                children: members
                                    .map(
                                      (a) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: GestureDetector(
                                          onTap: () {
                                            if (a.id == me.id) {
                                              if (widget.onNavigate != null) {
                                                widget.onNavigate!(5);
                                              } else {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) => Scaffold(
                                                      appBar: AppBar(
                                                        backgroundColor:
                                                            AppColors.surface,
                                                        leading: IconButton(
                                                          icon: const Icon(
                                                            Icons
                                                                .arrow_back_ios_rounded,
                                                            color: AppColors
                                                                .primary,
                                                            size: 20,
                                                          ),
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                context,
                                                              ),
                                                        ),
                                                        title: Text(
                                                          'My Profile',
                                                          style: T.h3,
                                                        ),
                                                      ),
                                                      body:
                                                          const ProfileScreen(),
                                                    ),
                                                  ),
                                                );
                                              }
                                              return;
                                            }
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    AlumniProfileScreen(
                                                      alumni: a,
                                                    ),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: AppColors.surface,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: AppColors.border,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppColors.primary
                                                      .withValues(alpha: 0.04),
                                                  blurRadius: 3,
                                                  offset: const Offset(0, 1),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                AvatarWidget(
                                                  initials: a.initials,
                                                  color: a.color,
                                                  size: 40,
                                                  imageUrl: a.avatarUrl,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        a.id == me.id
                                                            ? '${a.name} (You)'
                                                            : a.name,
                                                        style: T.t2,
                                                      ),
                                                      Text(
                                                        a.role ?? '',
                                                        style: T.caption,
                                                        overflow: TextOverflow
                                                            .ellipsis,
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
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
