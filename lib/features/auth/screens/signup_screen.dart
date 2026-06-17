import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/utils.dart';
import '../../../data/providers/providers.dart';
import '../../../widgets/common_widgets.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});
  @override
  ConsumerState<SignupScreen> createState() => _State();
}

class _State extends ConsumerState<SignupScreen> {
  final _name    = TextEditingController();
  final _email   = TextEditingController();
  final _roll    = TextEditingController();
  final _mobile  = TextEditingController();
  final _pass    = TextEditingController();
  final _confirm = TextEditingController();

  String _batch = K.batches.first;
  bool _obs = true, _loading = false;
  String? _err;
  ParsedRollId? _parsed;

  @override
  void initState() {
    super.initState();
    _roll.addListener(() => setState(() => _parsed = RollIdUtils.parse(_roll.text)));
  }

  @override
  void dispose() {
    _name.dispose(); _email.dispose(); _roll.dispose();
    _mobile.dispose(); _pass.dispose(); _confirm.dispose(); super.dispose();
  }

  Future<void> _submit() async {
    log('Signup submit started');
    log('Name=${_name.text}, Email=${_email.text}, Batch=$_batch, Roll=${_roll.text}, Mobile=${_mobile.text}');
    if (_name.text.isEmpty || _email.text.isEmpty || _pass.text.isEmpty) {
      log('Signup validation failed: missing required fields');
      setState(() => _err = 'Please fill in required fields.'); return;
    }
    if (_pass.text != _confirm.text) {
      log('Signup validation failed: passwords do not match');
      setState(() => _err = 'Passwords do not match.'); return;
    }
    if (_pass.text.length < 6) {
      log('Signup validation failed: password too short');
      setState(() => _err = 'Password must be at least 6 characters.'); return;
    }
    setState(() { _loading = true; _err = null; });
    log('Calling authProvider.signUp');
    final err = await ref.read(authProvider.notifier).signUp(
      name: _name.text, email: _email.text, password: _pass.text,
      batch: _batch,
      rollId: _roll.text.isEmpty ? null : _roll.text,
      mobile: _mobile.text.isEmpty ? null : _mobile.text,
    );
    log('Signup returned err=$err');
    if (mounted) {
      setState(() { _loading = false; _err = err; });
      if (err == null) {
        log('Signup succeeded, closing signup screen');
        Navigator.pop(context);
      }
    }
  }

  InputDecoration _dropDeco() => InputDecoration(
    filled: true, fillColor: AppColors.inputFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Stack(children: [
      SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            // Image.asset('assets/images/ju_logo.png', width: 50, height: 50),
            // const SizedBox(width: 12),
            Image.asset('assets/images/pmit_logo.png', width: 56, height: 56),
          ]),
          const SizedBox(height: 16),
          Center(child: Text('Create Account', style: T.h2)),
          const SizedBox(height: 4),
          Center(child: Text('Join the PMIT Alumni Network', style: T.small)),
          const SizedBox(height: 28),
          if (_err != null) ErrorBanner(message: _err!),

          AppTextField(label: 'Full Name *', hint: 'Md. Rahim Uddin', controller: _name),
          const SizedBox(height: 16),
          AppTextField(label: 'Email Address *', hint: 'your@email.com',
              controller: _email, keyboardType: TextInputType.emailAddress),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Roll ID (Optional)', hint: 'e.g. 251020',
            controller: _roll, keyboardType: TextInputType.number, maxLength: 6,
            helperText: _parsed?.display,
          ),
          if (_roll.text.isNotEmpty && _parsed == null)
            Padding(padding: const EdgeInsets.only(top: 4),
              child: Text('YY + Session(1=Spring,2=Summer,3=Fall) + 3-digit serial', style: T.caption)),
          const SizedBox(height: 16),

          // Mobile number — optional
          AppTextField(
            label: 'Mobile Number (Optional)', hint: '+880 1XXX XXXXXX',
            controller: _mobile, keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 16),

          Text('BATCH', style: T.label),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _batch, decoration: _dropDeco(),
            style: T.b1.copyWith(color: AppColors.textDark),
            dropdownColor: AppColors.surface,
            items: K.batches.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
            onChanged: (v) => setState(() => _batch = v!),
          ),
          const SizedBox(height: 16),

          AppTextField(label: 'Password *', hint: 'Min 6 characters',
              controller: _pass, obscureText: _obs,
              suffix: IconButton(
                icon: Icon(_obs ? Icons.visibility_off : Icons.visibility, color: AppColors.textMuted, size: 20),
                onPressed: () => setState(() => _obs = !_obs),
              )),
          const SizedBox(height: 16),
          AppTextField(label: 'Confirm Password *', hint: 'Repeat password',
              controller: _confirm, obscureText: true),
          const SizedBox(height: 28),

          AppButton(label: 'Create Account', onPressed: _submit, loading: _loading),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Already have an account? ', style: T.small),
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Text('Sign In', style: T.small.copyWith(color: AppColors.primaryLight, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 24),
        ]),
      ),
      if (_loading) Container(color: Colors.white38, child: const Center(child: CircularProgressIndicator())),
    ])),
  );
}
