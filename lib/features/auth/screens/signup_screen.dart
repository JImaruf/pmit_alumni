import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/constants/app_constants.dart';
import 'package:pmit_alumni/core/helper/pmit_batch_helper.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/core/utils/utils.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import '../../../widgets/common_widgets.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});
  @override
  ConsumerState<SignupScreen> createState() => _State();
}

class _State extends ConsumerState<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _roll = TextEditingController();
  final _mobile = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();

  String _batch = PmitBatchHelper.batches.first;
  String _lastRollText = '';
  bool _obs = true, _loading = false, _registered = false;
  String? _err;
  ParsedRollId? _parsed;

  @override
  void initState() {
    super.initState();
    _roll.addListener(() {
      final text = _roll.text;
      final parsed = RollIdUtils.parse(text);
      setState(() {
        _parsed = parsed;
        if (text != _lastRollText) {
          _lastRollText = text;
          final detectedBatch = parsed?.batch;
          if (detectedBatch != null &&
              PmitBatchHelper.batches.contains(detectedBatch)) {
            _batch = detectedBatch;
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _roll.dispose();
    _mobile.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    log('Signup submit started');
    if (_name.text.isEmpty || _email.text.isEmpty || _pass.text.isEmpty) {
      setState(() => _err = 'Please fill in required fields.');
      AppToast.error('Please fill in required fields.');
      return;
    }
    if (_pass.text != _confirm.text) {
      setState(() => _err = 'Passwords do not match.');
      AppToast.error('Passwords do not match.');
      return;
    }
    if (_pass.text.length < 6) {
      setState(() => _err = 'Password must be at least 6 characters.');
      AppToast.error('Password must be at least 6 characters.');
      return;
    }
    setState(() {
      _loading = true;
      _err = null;
    });
    final result = await ref
        .read(authProvider.notifier)
        .signUp(
          name: _name.text,
          email: _email.text,
          password: _pass.text,
          batch: _batch,
          rollId: _roll.text.isEmpty ? null : _roll.text,
          mobile: _mobile.text.isEmpty ? null : _mobile.text,
        );
    if (mounted) {
      if (result == 'SIGNUP_PENDING') {
        setState(() {
          _loading = false;
          _registered = true;
          _err = null;
        });
      } else {
        setState(() {
          _loading = false;
          _err = result;
        });
      }
    }
  }

  InputDecoration _dropDeco() => InputDecoration(
    filled: true,
    fillColor: AppColors.inputFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Show pending approval success screen after registration
    if (_registered)
      return _PendingApprovalSuccess(onGoLogin: () => Navigator.pop(context));
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Image.asset('assets/images/ju_logo.png', width: 50, height: 50),
                      // const SizedBox(width: 12),
                      Image.asset(
                        'assets/images/pmit_logo.png',
                        width: 56,
                        height: 56,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(child: Text('Create Account', style: T.h2)),
                  const SizedBox(height: 4),
                  Center(
                    child: Text('Join the PMIT Alumni Network', style: T.small),
                  ),
                  const SizedBox(height: 28),
                  if (_err != null) ErrorBanner(message: _err!),

                  AppTextField(
                    label: 'Full Name *',
                    hint: 'Enter Your Name',
                    controller: _name,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    label: 'Email Address *',
                    hint: 'Enter Your Email',
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    label: 'Roll ID (Optional)',
                    hint: 'e.g. 251020',
                    controller: _roll,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    helperText: _parsed?.display,
                  ),
                  if (_roll.text.isNotEmpty && _parsed == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'YY + Session(1=Spring,2=Summer,3=Fall) + 3-digit serial',
                        style: T.caption,
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Mobile number — optional
                  AppTextField(
                    label: 'Mobile Number (Optional)',
                    hint: '+880 1XXX XXXXXX',
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Text('BATCH', style: T.label),
                      if (_parsed?.batch != null &&
                          _batch == _parsed!.batch) ...[
                        const SizedBox(width: 8),
                        Text(
                          'Auto-detected from Roll ID',
                          style: T.caption.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _batch,
                    decoration: _dropDeco(),
                    style: T.b1.copyWith(color: AppColors.textDark),
                    dropdownColor: AppColors.surface,
                    items: PmitBatchHelper.batches
                        .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                        .toList(),
                    onChanged: (v) => setState(() => _batch = v!),
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    label: 'Password *',
                    hint: 'Min 6 characters',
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
                  const SizedBox(height: 16),
                  AppTextField(
                    label: 'Confirm Password *',
                    hint: 'Repeat password',
                    controller: _confirm,
                    obscureText: true,
                  ),
                  const SizedBox(height: 28),

                  AppButton(
                    label: 'Create Account',
                    onPressed: _submit,
                    loading: _loading,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Already have an account? ', style: T.small),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Text(
                          'Sign In',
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
}

// ── Pending approval success widget ──────────────────────────────

class _PendingApprovalSuccess extends StatelessWidget {
  final VoidCallback onGoLogin;
  const _PendingApprovalSuccess({required this.onGoLogin});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFF8E1), Color(0xFFFFECB3)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFD54F), width: 2),
                ),
                child: const Icon(
                  Icons.hourglass_top_rounded,
                  color: Color(0xFFF57F17),
                  size: 48,
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Registration Successful!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A2E),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Your account is pending admin approval.\nYou will be able to log in once the admin approves your request.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF6B7280),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onGoLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Go to Login',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
