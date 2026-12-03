import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import 'package:pmit_alumni/core/services/session_service.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _State();
}

class _State extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _obs = true, _loading = false, _isAdmin = false, _rememberMe = false;
  String? _err;
  bool _pendingApproval = false;

  @override
  void initState() {
    super.initState();
    _rememberMe = SessionService.rememberMe;
    _isAdmin = SessionService.savedRole == SessionService.roleAdmin;
    if (_rememberMe) {
      _email.text = SessionService.savedEmail ?? '';
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _email.text.trim();
    final password = _pass.text;

    // Inline validation — show short toast + inline error banner
    if (email.isEmpty || password.isEmpty) {
      const msg = 'Please enter email and password.';
      setState(() {
        _err = msg;
        _pendingApproval = false;
      });
      AppToast.error(msg);
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      const msg = 'Please enter a valid email address.';
      setState(() {
        _err = msg;
        _pendingApproval = false;
      });
      AppToast.error(msg);
      return;
    }
    setState(() {
      _loading = true;
      _err = null;
      _pendingApproval = false;
    });

    final err = await ref
        .read(authProvider.notifier)
        .signIn(
          email: email,
          password: password,
          rememberMe: _rememberMe,
        );

    if (mounted) {
      if (err == 'PENDING_APPROVAL') {
        // Toast already shown by AuthNotifier; also show inline pending banner
        setState(() {
          _loading = false;
          _pendingApproval = true;
          _err = null;
        });
      } else if (err != null) {
        // Toast already shown by AuthNotifier; keep inline banner for UX clarity
        setState(() {
          _loading = false;
          _err = err;
        });
      } else {
        // Success — toast already shown; state will route away automatically
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 40),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/pmit_logo.png',
                      width: 68,
                      height: 68,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'JAHANGIRNAGAR UNIVERSITY',
                  style: T.label.copyWith(
                    color: AppColors.goldDark,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 6),
                Text('PMIT Alumni', style: T.h1),
                const SizedBox(height: 4),
                Text(
                  'Professional Masters in Information Technology',
                  style: T.caption,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),

                // -- Alumni / Admin toggle
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.inputFill,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      _TabBtn(
                        label: 'Alumni',
                        icon: Icons.school_rounded,
                        selected: !_isAdmin,
                        onTap: () async {
                          await SessionService.updateRole(
                            SessionService.roleAlumni,
                          );
                          setState(() {
                            _isAdmin = false;
                            _err = null;
                            _pendingApproval = false;
                          });
                        },
                      ),
                      _TabBtn(
                        label: 'Admin',
                        icon: Icons.admin_panel_settings_rounded,
                        selected: _isAdmin,
                        onTap: () async {
                          await SessionService.updateRole(
                            SessionService.roleAdmin,
                          );
                          setState(() {
                            _isAdmin = true;
                            _err = null;
                            _pendingApproval = false;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // -- Pending approval banner
                if (_pendingApproval)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFFD54F)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                'Not Approved Yet',
                                style: T.t2.copyWith(
                                  color: const Color(0xFFF57F17),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Your account is not approved yet. Please contact with admin.',
                                style: T.small.copyWith(
                                  color: const Color(0xFF7B5800),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_err != null) ErrorBanner(message: _err!),
                AppTextField(
                  label: _isAdmin ? 'Admin Email' : 'Email Address',
                  hint: _isAdmin ? 'admin@pmit.edu' : 'your@email.com',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Password',
                  hint: '••••••••',
                  controller: _pass,
                  obscureText: _obs,
                  suffix: IconButton(
                    icon: Icon(
                      _obs ? Icons.visibility_off : Icons.visibility,
                      color: AppColors.textMuted,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obs = !_obs),
                  ),
                ),
                const SizedBox(height: 12),

                // -- Remember Me + Forgot Password row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Remember Me checkbox
                    GestureDetector(
                      onTap: () => setState(() => _rememberMe = !_rememberMe),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: Checkbox(
                              value: _rememberMe,
                              onChanged: (v) =>
                                  setState(() => _rememberMe = v ?? false),
                              activeColor: AppColors.primary,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Remember me',
                            style: T.small.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    // Forgot password
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ForgotPasswordScreen(
                            initialEmail: _email.text.trim(),
                          ),
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Forgot Password?',
                        style: T.small.copyWith(
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                AppButton(
                  label: _isAdmin ? 'Sign In as Admin' : 'Sign In',
                  onPressed: _login,
                  loading: _loading,
                ),
                const SizedBox(height: 20),
                if (!_isAdmin)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text("Don't have an account? ", style: T.small),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SignupScreen(),
                          ),
                        ),
                        child: Text(
                          'Sign Up',
                          style: T.small.copyWith(
                            color: AppColors.primaryLight,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
          if (_loading)
            Container(
              color: Colors.white38,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    ),
  );
}

// -- Toggle button widget

class _TabBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _TabBtn({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                )
              : null,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: T.t2.copyWith(
                color: selected ? Colors.white : AppColors.textMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
