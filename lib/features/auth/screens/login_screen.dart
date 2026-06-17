import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/providers/providers.dart';
import '../../../widgets/common_widgets.dart';
import 'signup_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _State();
}

class _State extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _pass  = TextEditingController();
  bool _obs = true, _loading = false;
  String? _err;

  @override
  void dispose() { _email.dispose(); _pass.dispose(); super.dispose(); }

  Future<void> _login() async {
    if (_email.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _err = 'Please fill in all fields.'); return;
    }
    setState(() { _loading = true; _err = null; });
    final err = await ref.read(authProvider.notifier)
        .signIn(email: _email.text, password: _pass.text);
    if (mounted) setState(() { _loading = false; _err = err; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Stack(children: [
      SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(children: [
          const SizedBox(height: 40),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            // Image.asset('assets/images/ju_logo.png', width: 60, height: 60),
            // const SizedBox(width: 16),
            Image.asset('assets/images/pmit_logo.png', width: 68, height: 68),
          ]),
          const SizedBox(height: 16),
          Text('JAHANGIRNAGAR UNIVERSITY',
              style: T.label.copyWith(color: AppColors.goldDark, letterSpacing: 2)),
          const SizedBox(height: 6),
          Text('PMIT Alumni', style: T.h1),
          const SizedBox(height: 4),
          Text('Professional Masters in Information Technology',
              style: T.caption, textAlign: TextAlign.center),
          const SizedBox(height: 40),
          if (_err != null) ErrorBanner(message: _err!),
          AppTextField(label: 'Email Address', hint: 'your@email.com',
              controller: _email, keyboardType: TextInputType.emailAddress),
          const SizedBox(height: 16),
          AppTextField(label: 'Password', hint: '••••••••',
              controller: _pass, obscureText: _obs,
              suffix: IconButton(
                icon: Icon(_obs ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.textMuted, size: 20),
                onPressed: () => setState(() => _obs = !_obs),
              )),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight,
            child: TextButton(onPressed: () {},
                child: Text('Forgot Password?', style: T.small.copyWith(color: AppColors.gold)))),
          const SizedBox(height: 8),
          AppButton(label: 'Sign In', onPressed: _login, loading: _loading),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text("Don't have an account? ", style: T.small),
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupScreen())),
              child: Text('Sign Up', style: T.small.copyWith(color: AppColors.primaryLight, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 24),
        ]),
      ),
      if (_loading) Container(color: Colors.white38,
          child: const Center(child: CircularProgressIndicator())),
    ])),
  );
}
