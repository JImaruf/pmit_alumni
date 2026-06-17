import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/utils.dart';
import '../models/user_model.dart';

class AuthRepository {
  User?    get currentUser    => supabase.auth.currentUser;
  Session? get currentSession => supabase.auth.currentSession;
  Stream<AuthState> get authState => supabase.auth.onAuthStateChange;

  Future<UserModel> signUp({
    required String name, required String email,
    required String password, required String batch,
    String? rollId, String? mobile,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedName = name.trim();
    final trimmedRoll = rollId?.trim();
    final trimmedMobile = mobile?.trim();
    final res = await supabase.auth.signUp(
      email: trimmedEmail, password: password,
      data: {'name': trimmedName},
    );
    log('AuthRepository.signUp response user=${res.user}, ');
    if (res.user == null) throw Exception('Sign up failed. Response user is null.');
    final uid = res.user!.id;
    final ci  = DateTime.now().millisecond % 6;
    final row = {
      'id': uid, 'name': trimmedName, 'email': trimmedEmail,
      'roll_id': trimmedRoll?.isEmpty == true ? null : trimmedRoll,
      'batch': batch, 'color_index': ci, 'skills': <String>[],
      'mobile': trimmedMobile?.isEmpty == true ? null : trimmedMobile,
    };
    log('AuthRepository.signUp upserting profile row=$row');
    await supabase.from(K.profiles).upsert(row);
    log('AuthRepository.signUp succeeded for uid=$uid');
    return UserModel(id: uid, name: trimmedName, email: trimmedEmail,
        rollId: trimmedRoll, batch: batch, mobile: trimmedMobile,
        colorIndex: ci, createdAt: DateTime.now());
  }

  Future<UserModel> signIn({required String email, required String password}) async {
    final res = await supabase.auth.signInWithPassword(
        email: email.trim(), password: password);
    if (res.user == null) throw Exception('Login failed.');
    final row = await supabase.from(K.profiles).select().eq('id', res.user!.id).single();
    return UserModel.fromMap(row);
  }

  Future<void> signOut() => supabase.auth.signOut();

  Future<UserModel?> fetchProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    try {
      final row = await supabase.from(K.profiles).select().eq('id', uid).single();
      return UserModel.fromMap(row);
    } catch (_) { return null; }
  }
}
