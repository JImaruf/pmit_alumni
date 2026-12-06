import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_text_styles.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/search/search_screen.dart';
import 'features/companies/companies_screen.dart';
import 'features/feed/screens/feed_screen.dart';
import 'features/chat/screens/chat_list_screen.dart';
import 'features/profile/screens/profile_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});
  @override
  ConsumerState<HomeShell> createState() => _State();
}

class _State extends ConsumerState<HomeShell> {
  int _i = 0;
  void _go(int i) => setState(() => _i = i);

  static const _nav = [
    (icon: Icons.home_outlined,               active: Icons.home_rounded,               label: 'Home'),
    (icon: Icons.search_outlined,             active: Icons.search_rounded,             label: 'Search'),
    (icon: Icons.business_outlined,           active: Icons.business_rounded,           label: 'Work'),
    (icon: Icons.dynamic_feed_outlined,       active: Icons.dynamic_feed_rounded,       label: 'Feed'),
    (icon: Icons.chat_bubble_outline_rounded, active: Icons.chat_bubble_rounded,        label: 'Chat'),
    (icon: Icons.person_outline_rounded,      active: Icons.person_rounded,             label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(onNavigate: _go),
      const SearchScreen(),
      CompaniesScreen(onNavigate: _go),
      const FeedScreen(),
      const ChatListScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _i, children: screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.borderLight)),
          boxShadow: [BoxShadow(color: Color(0x0A2563EB), blurRadius: 12, offset: Offset(0, -2))],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: List.generate(_nav.length, (i) {
                final item = _nav[i];
                final sel  = _i == i;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => _go(i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(sel ? item.active : item.icon,
                          color: sel ? AppColors.primary : AppColors.textMuted, size: 22),
                      const SizedBox(height: 2),
                      Text(item.label, style: T.label.copyWith(
                          color: sel ? AppColors.primary : AppColors.textMuted,
                          fontSize: 9, letterSpacing: 0)),
                      const SizedBox(height: 2),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: sel ? 16 : 0, height: 3,
                        decoration: BoxDecoration(
                            color: AppColors.primary, borderRadius: BorderRadius.circular(2)),
                      ),
                    ]),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
