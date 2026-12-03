import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final String initialEmail;

  const ForgotPasswordScreen({
    super.key,
    this.initialEmail = '',
  });

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _otpSent = false;
  bool _otpVerified = false;
  bool _loading = false;
  bool _obsPass = true;
  bool _obsConfirm = true;
  String? _err;

  Timer? _cooldownTimer;
  int _resendSeconds = 0;

  @override
  void initState() {
    super.initState();
    _emailCtrl.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendOtp() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _err = 'Please enter a valid email address.');
      AppToast.error('Please enter a valid email address.');
      return;
    }

    setState(() {
      _loading = true;
      _err = null;
    });

    final err = await ref
        .read(authProvider.notifier)
        .sendPasswordResetOtp(email);

    if (!mounted) return;
    if (err != null) {
      setState(() {
        _loading = false;
        _err = err;
      });
      AppToast.error(err);
      return;
    }

    _startCooldown();
    setState(() {
      _loading = false;
      _otpSent = true;
      _otpVerified = false;
      _err = null;
    });
    AppToast.success('Verification code sent to $email');
  }

  Future<void> _resetPassword() async {
    final email = _emailCtrl.text.trim();
    final otp = _otpCtrl.text.trim();
    final pass = _passCtrl.text;
    final confirm = _confirmCtrl.text;

    if (!_otpVerified && otp.isEmpty) {
      setState(() => _err = 'Please enter the verification code from your email.');
      AppToast.error('Please enter the verification code.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _err = 'Password must be at least 6 characters.');
      AppToast.error('Password must be at least 6 characters.');
      return;
    }
    if (pass != confirm) {
      setState(() => _err = 'Passwords do not match.');
      AppToast.error('Passwords do not match.');
      return;
    }

    setState(() {
      _loading = true;
      _err = null;
    });

    final auth = ref.read(authProvider.notifier);

    // Step 1: Verify OTP once (creates a temporary recovery session)
    if (!_otpVerified) {
      final verifyErr = await auth.verifyRecoveryOtp(email: email, otp: otp);
      if (!mounted) return;
      if (verifyErr != null) {
        setState(() {
          _loading = false;
          _err = verifyErr;
        });
        AppToast.error(verifyErr);
        return;
      }
      setState(() => _otpVerified = true);
    }

    // Step 2: Update password and sign out of recovery session
    final updateErr = await auth.updateRecoveredPassword(pass);
    if (!mounted) return;

    if (updateErr != null) {
      setState(() {
        _loading = false;
        _err = updateErr;
      });
      AppToast.error(updateErr);
      return;
    }

    setState(() => _loading = false);
    AppToast.success('Password updated! Please sign in with your new password.');
    Navigator.pop(context);
  }

  Future<void> _handleBack() async {
    if (_otpVerified) {
      await ref.read(authProvider.notifier).clearRecoverySessionIfAny();
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_otpVerified,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && _otpVerified) {
          await ref.read(authProvider.notifier).clearRecoverySessionIfAny();
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_rounded,
              color: AppColors.primary,
              size: 20,
            ),
            onPressed: _handleBack,
          ),
          title: Text('Reset Password', style: T.h3),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: AppColors.primaryTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_reset_rounded,
                      color: AppColors.primary,
                      size: 40,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    _otpSent ? 'Enter Verification Code' : 'Forgot Password?',
                    style: T.h2,
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _otpSent
                        ? 'Check your email (${_emailCtrl.text.trim()}) for the verification code and choose a new password.'
                        : 'Enter your registered email address and we will send you a verification code.',
                    style: T.small,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),

                if (_err != null) ErrorBanner(message: _err!),

                if (!_otpSent) ...[
                  AppTextField(
                    label: 'Email Address',
                    hint: 'your@email.com',
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 20),
                  AppButton(
                    label: 'Send Verification Code',
                    icon: Icons.mark_email_read_outlined,
                    onPressed: _sendOtp,
                    loading: _loading,
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _otpVerified
                          ? AppColors.success.withValues(alpha: 0.1)
                          : AppColors.primaryFaint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _otpVerified
                            ? AppColors.success.withValues(alpha: 0.4)
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _otpVerified
                              ? Icons.verified_rounded
                              : Icons.info_outline_rounded,
                          color: _otpVerified
                              ? AppColors.success
                              : AppColors.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _otpVerified
                                ? 'Code verified! Enter your new password below.'
                                : 'Code sent to ${_emailCtrl.text.trim()}',
                            style: T.caption.copyWith(
                              color: _otpVerified
                                  ? AppColors.success
                                  : AppColors.textDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!_otpVerified)
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () {
                                    _cooldownTimer?.cancel();
                                    setState(() {
                                      _otpSent = false;
                                      _resendSeconds = 0;
                                      _err = null;
                                    });
                                  },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Change',
                              style: T.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (!_otpVerified) ...[
                    AppTextField(
                      label: 'Verification Code (OTP)',
                      hint: 'Enter 6-digit code',
                      controller: _otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: (_resendSeconds > 0 || _loading)
                            ? null
                            : _sendOtp,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _resendSeconds > 0
                              ? 'Resend code in ${_resendSeconds}s'
                              : 'Resend code',
                          style: T.small.copyWith(
                            color: _resendSeconds > 0
                                ? AppColors.textMuted
                                : AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  AppTextField(
                    label: 'New Password',
                    hint: 'Min 6 characters',
                    controller: _passCtrl,
                    obscureText: _obsPass,
                    suffix: IconButton(
                      icon: Icon(
                        _obsPass ? Icons.visibility_off : Icons.visibility,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obsPass = !_obsPass),
                    ),
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    label: 'Confirm New Password',
                    hint: 'Re-enter new password',
                    controller: _confirmCtrl,
                    obscureText: _obsConfirm,
                    suffix: IconButton(
                      icon: Icon(
                        _obsConfirm ? Icons.visibility_off : Icons.visibility,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obsConfirm = !_obsConfirm),
                    ),
                  ),
                  const SizedBox(height: 22),

                  AppButton(
                    label: 'Reset Password',
                    icon: Icons.check_circle_outline_rounded,
                    onPressed: _resetPassword,
                    loading: _loading,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
