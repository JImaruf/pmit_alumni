import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/services/chat_read_service.dart';
import 'core/services/session_service.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/providers.dart';
import 'features/admin/admin_shell.dart';
import 'features/auth/screens/login_screen.dart';
import 'home_shell.dart';

// ─────────────────────────────────────────────────────────────────
// 🔑  Replace these with your actual Supabase project credentials
//     Dashboard → Project Settings → API
// ─────────────────────────────────────────────────────────────────
const _supabaseUrl = 'https://byfgvepdypazdejhbrcu.supabase.co';
const _supabaseAnon =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ5Zmd2ZXBkeXBhemRlamhicmN1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzY1NTgzODIsImV4cCI6MjA5MjEzNDM4Mn0.8NhBhgQnbpZ-0WLoJvF8Su7Uni0rU_PPCqBKxk1Qjuk';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialise Hive for local session & read-state persistence
  await Hive.initFlutter();
  await SessionService.init();
  await ChatReadService.init();

  await Supabase.initialize(
    url: _supabaseUrl,
    anonKey: _supabaseAnon,
    // Enables Realtime globally (needed for stream() queries)
    realtimeClientOptions: const RealtimeClientOptions(
      logLevel: RealtimeLogLevel.info,
    ),
  );

  runApp(const ProviderScope(child: PMITAlumniApp()));
}

class PMITAlumniApp extends StatelessWidget {
  const PMITAlumniApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PMIT Alumni',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: const _Root(),
  );
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);

    return authState.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) => const LoginScreen(),
      data: (user) {
        if (user == null) return const LoginScreen();
        if (user.isAdmin &&
            SessionService.savedRole == SessionService.roleAdmin) {
          print("3333333333333333${SessionService.savedRole}");
          return const AdminShell();
        }
        return const HomeShell();
      },
    );
  }
}
