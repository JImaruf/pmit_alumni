import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/utils.dart';
import '../models/user_model.dart';

class UserRepository {
  Future<List<UserModel>> fetchAll({String? excludeId}) async {
    final data = await supabase.from(K.profiles).select().order('created_at', ascending: false);
    return (data as List).map((e) => UserModel.fromMap(e as Map<String, dynamic>))
        .where((u) => u.id != excludeId).toList();
  }

  Stream<List<UserModel>> streamAll({String? excludeId}) =>
      supabase.from(K.profiles).stream(primaryKey: ['id'])
          .order('created_at', ascending: false)
          .map((d) => d.map((e) => UserModel.fromMap(e))
              .where((u) => u.id != excludeId).toList());

  Future<List<UserModel>> search(String q, {String? excludeId}) async {
    final all = await fetchAll(excludeId: excludeId);
    final ql = q.toLowerCase();
    return all.where((u) =>
        u.name.toLowerCase().contains(ql) ||
        (u.company?.toLowerCase().contains(ql) ?? false) ||
        (u.role?.toLowerCase().contains(ql) ?? false) ||
        u.batch.toLowerCase().contains(ql)).toList();
  }

  Future<UserModel> updateProfile(String uid, Map<String, dynamic> updates) async {
    final row = await supabase.from(K.profiles).update(updates).eq('id', uid).select().single();
    return UserModel.fromMap(row);
  }

  Future<String> uploadAvatar(String uid, File file) async {
    final ext  = p.extension(file.path).replaceFirst('.', '').toLowerCase();
    final path = 'avatars/$uid.${ext.isEmpty ? "jpg" : ext}';
    await supabase.storage.from(K.avatarsBucket).upload(path, file,
        fileOptions: const FileOptions(upsert: true));
    final url = supabase.storage.from(K.avatarsBucket).getPublicUrl(path);
    await supabase.from(K.profiles).update({'avatar_url': url}).eq('id', uid);
    return url;
  }

  // ── Admin methods ──────────────────────────────────────────────────

  /// Returns all users with status = 'pending'
  Future<List<UserModel>> fetchPendingUsers() async {
    final data = await supabase
        .from(K.profiles)
        .select()
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return (data as List).map((e) => UserModel.fromMap(e as Map<String, dynamic>)).toList();
  }

  /// Streams pending users in real-time
  Stream<List<UserModel>> streamPendingUsers() =>
      supabase.from(K.profiles).stream(primaryKey: ['id'])
          .eq('status', 'pending')
          .order('created_at', ascending: true)
          .map((d) => d.map((e) => UserModel.fromMap(e)).toList());

  /// Streams all non-admin users (approved + rejected)
  Stream<List<UserModel>> streamAllGeneralUsers() =>
      supabase.from(K.profiles).stream(primaryKey: ['id'])
          .eq('is_admin', false)
          .order('created_at', ascending: false)
          .map((d) => d.map((e) => UserModel.fromMap(e)).toList());

  Future<void> approveUser(String uid) async {
    await supabase.from(K.profiles).update({'status': 'approved'}).eq('id', uid);
  }

  Future<void> rejectUser(String uid) async {
    await supabase.from(K.profiles).update({'status': 'rejected'}).eq('id', uid);
  }

  /// Deletes the user's profile row and all their posts.
  /// Their Supabase Auth account remains but they cannot log in.
  Future<void> deleteUser(String uid) async {
    // Delete their posts first
    await supabase.from(K.posts).delete().eq('author_id', uid);
    // Delete profile row
    await supabase.from(K.profiles).delete().eq('id', uid);
  }
}
