import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/providers/providers.dart';
import 'admin_pending_screen.dart';
import 'admin_users_screen.dart';
import 'admin_feed_screen.dart';
import 'events/admin_events_screen.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});
  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _i = 0;

  static const _nav = [
    (icon: Icons.pending_actions_outlined, active: Icons.pending_actions_rounded,   label: 'Approvals'),
    (icon: Icons.people_outline_rounded,   active: Icons.people_rounded,            label: 'Users'),
    (icon: Icons.dynamic_feed_outlined,    active: Icons.dynamic_feed_rounded,      label: 'Feed'),
    (icon: Icons.event_outlined,           active: Icons.event_rounded,             label: 'Events'),
  ];

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out of the admin panel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: T.b2.copyWith(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(authProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final screens = const [
      AdminPendingScreen(),
      AdminUsersScreen(),
      AdminFeedScreen(),
      AdminEventsScreen(),
    ];

    return Scaffold(
      // Admin top bar
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        titleSpacing: 16,
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight]),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.admin_panel_settings_rounded,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Admin Panel', style: T.t2.copyWith(color: AppColors.primary)),
            if (me != null)
              Text(me.name, style: T.caption),
          ]),
        ]),
        actions: [
          IconButton(
            onPressed: _signOut,
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded, color: Colors.red, size: 22),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: AppColors.borderLight)),
      ),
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
                    onTap: () => setState(() => _i = i),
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
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(2)),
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
