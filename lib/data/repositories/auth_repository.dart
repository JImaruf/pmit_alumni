import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pmit_alumni/core/constants/app_constants.dart';
import 'package:pmit_alumni/core/utils/utils.dart';
import 'package:pmit_alumni/data/models/user_model.dart';

class AuthRepository {
  User? get currentUser => supabase.auth.currentUser;
  Session? get currentSession => supabase.auth.currentSession;
  Stream<AuthState> get authState => supabase.auth.onAuthStateChange;

  Future<UserModel> signUp({
    required String name,
    required String email,
    required String password,
    required String batch,
    String? rollId,
    String? mobile,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedName = name.trim();
    final trimmedRoll = rollId?.trim();
    final trimmedMobile = mobile?.trim();
    final res = await supabase.auth.signUp(
      email: trimmedEmail,
      password: password,
      data: {'name': trimmedName},
    );
    log('AuthRepository.signUp response user=${res.user}');
    if (res.user == null)
      throw Exception('Sign up failed. Response user is null.');
    final uid = res.user!.id;
    final ci = DateTime.now().millisecond % 6;
    final row = {
      'id': uid, 'name': trimmedName, 'email': trimmedEmail,
      'roll_id': trimmedRoll?.isEmpty == true ? null : trimmedRoll,
      'batch': batch, 'color_index': ci, 'skills': <String>[],
      'mobile': trimmedMobile?.isEmpty == true ? null : trimmedMobile,
      'status': 'pending', // ← new users start as pending
      'is_admin': false,
    };
    log('AuthRepository.signUp upserting profile row=$row');
    await supabase.from(Repository.profiles).upsert(row);
    // Sign out immediately so pending user can't access the app
    await supabase.auth.signOut();
    log('AuthRepository.signUp succeeded for uid=$uid, status=pending');
    return UserModel(
      id: uid,
      name: trimmedName,
      email: trimmedEmail,
      rollId: trimmedRoll,
      batch: batch,
      mobile: trimmedMobile,
      colorIndex: ci,
      createdAt: DateTime.now(),
      status: 'pending',
    );
  }

  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    final res = await supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    if (res.user == null) throw Exception('Login failed.');
    final row = await supabase
        .from(Repository.profiles)
        .select()
        .eq('id', res.user!.id)
        .single();
    final user = UserModel.fromMap(row);

    // Admin can always log in
    if (user.isAdmin) return user;

    // Check approval status for general users
    if (user.status == 'pending') {
      await supabase.auth.signOut();
      throw Exception('PENDING_APPROVAL');
    }
    if (user.status == 'rejected') {
      await supabase.auth.signOut();
      throw Exception('ACCOUNT_REJECTED');
    }
    return user;
  }

  Future<void> signOut() => supabase.auth.signOut();

  /// Sends a password recovery email containing a 6-digit OTP token.
  Future<void> sendPasswordResetOtp(String email) async {
    await supabase.auth.resetPasswordForEmail(email.trim());
  }

  /// Verifies the 6-digit password recovery OTP sent to [email].
  Future<void> verifyRecoveryOtp({
    required String email,
    required String otp,
  }) async {
    await supabase.auth.verifyOTP(
      email: email.trim(),
      token: otp.trim(),
      type: OtpType.recovery,
    );
  }

  /// Updates the password for the active recovery session and signs out cleanly.
  Future<void> updateRecoveredPassword(String newPassword) async {
    await supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
    await supabase.auth.signOut();
  }

  Future<UserModel?> fetchProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    try {
      final row = await supabase
          .from(Repository.profiles)
          .select()
          .eq('id', uid)
          .single();
      final user = UserModel.fromMap(row);
      // If session lingered for a pending/rejected user, sign them out
      if (!user.isAdmin && user.status != 'approved') {
        await supabase.auth.signOut();
        return null;
      }
      return user;
    } catch (_) {
      return null;
    }
  }
}
