import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pmit_alumni/core/constants/app_constants.dart';
import 'package:pmit_alumni/core/utils/utils.dart';
import 'package:pmit_alumni/data/models/user_model.dart';

class UserRepository {
  /// Fetches approved alumni profiles only (used on the alumni side of the app).
  Future<List<UserModel>> fetchAll({String? excludeId}) async {
    final data = await supabase
        .from(Repository.profiles)
        .select()
        .eq('status', 'approved')
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
        .where((u) => u.isApproved && u.id != excludeId)
        .toList();
  }

  /// Streams approved alumni profiles only.
  Stream<List<UserModel>> streamAll({String? excludeId}) => supabase
      .from(Repository.profiles)
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map(
        (d) => d
            .map((e) => UserModel.fromMap(e))
            .where((u) => u.isApproved && u.id != excludeId)
            .toList(),
      );

  Future<UserModel?> fetchUserById(String uid) async {
    final data = await supabase
        .from(Repository.profiles)
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (data == null) return null;
    return UserModel.fromMap(data);
  }

  Stream<UserModel?> streamUserById(String uid) => supabase
      .from(Repository.profiles)
      .stream(primaryKey: ['id'])
      .eq('id', uid)
      .map((d) => d.isEmpty ? null : UserModel.fromMap(d.first));

  // ── In-Memory User Cache for Scalable Profile Lookups ──────────────
  final Map<String, UserModel> _cachedUsers = {};

  /// Prime or update user cache
  void cacheUser(UserModel user) {
    _cachedUsers[user.id] = user;
  }

  /// Batch-fetch users by a list of IDs (e.g. for inbox conversation participants).
  Future<List<UserModel>> fetchUsersByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    try {
      final data = await supabase
          .from(Repository.profiles)
          .select()
          .inFilter('id', ids);
      return (data as List)
          .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get multiple users by IDs using in-memory cache, querying only uncached IDs.
  Future<Map<String, UserModel>> getUsersMap(List<String> uids) async {
    final uniqueIds = uids.toSet().toList();
    final missing = uniqueIds.where((id) => !_cachedUsers.containsKey(id)).toList();
    if (missing.isNotEmpty) {
      final fetched = await fetchUsersByIds(missing);
      for (final u in fetched) {
        _cachedUsers[u.id] = u;
      }
    }
    return {
      for (final id in uniqueIds)
        if (_cachedUsers.containsKey(id)) id: _cachedUsers[id]!,
    };
  }

  /// Server-side search for approved users by name, batch, company, role, or rollId.
  Future<List<UserModel>> searchUsersServerSide(
    String query, {
    String? excludeId,
    int limit = 30,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    try {
      var builder = supabase
          .from(Repository.profiles)
          .select()
          .eq('status', 'approved');

      if (excludeId != null && excludeId.isNotEmpty) {
        builder = builder.neq('id', excludeId);
      }

      final data = await builder
          .or('name.ilike.%$q%,batch.ilike.%$q%,company.ilike.%$q%,role.ilike.%$q%')
          .order('name', ascending: true)
          .limit(limit);

      final list = (data as List)
          .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
          .toList();
      for (final u in list) {
        _cachedUsers[u.id] = u;
      }
      return list;
    } catch (e) {
      // Fallback in case PostgREST or filter fails
      final all = await fetchAll(excludeId: excludeId);
      final ql = q.toLowerCase();
      final list = all
          .where(
            (u) =>
                u.isApproved &&
                (u.name.toLowerCase().contains(ql) ||
                    (u.company?.toLowerCase().contains(ql) ?? false) ||
                    (u.role?.toLowerCase().contains(ql) ?? false) ||
                    (u.rollId?.toLowerCase().contains(ql) ?? false) ||
                    u.batch.toLowerCase().contains(ql)),
          )
          .take(limit)
          .toList();
      for (final u in list) {
        _cachedUsers[u.id] = u;
      }
      return list;
    }
  }

  Future<List<UserModel>> search(String q, {String? excludeId}) async {
    final all = await fetchAll(excludeId: excludeId);
    final ql = q.toLowerCase();
    return all
        .where(
          (u) =>
              u.isApproved &&
              (u.name.toLowerCase().contains(ql) ||
                  (u.company?.toLowerCase().contains(ql) ?? false) ||
                  (u.role?.toLowerCase().contains(ql) ?? false) ||
                  (u.rollId?.toLowerCase().contains(ql) ?? false) ||
                  u.batch.toLowerCase().contains(ql)),
        )
        .toList();
  }

  Future<UserModel> updateProfile(
    String uid,
    Map<String, dynamic> updates,
  ) async {
    final row = await supabase
        .from(Repository.profiles)
        .update(updates)
        .eq('id', uid)
        .select()
        .single();
    return UserModel.fromMap(row);
  }

  Future<String> uploadAvatar(String uid, File file) async {
    final ext = p.extension(file.path).replaceFirst('.', '').toLowerCase();
    final path = 'avatars/$uid.${ext.isEmpty ? "jpg" : ext}';
    await supabase.storage
        .from(Repository.avatarsBucket)
        .upload(path, file, fileOptions: const FileOptions(upsert: true));
    final url = supabase.storage
        .from(Repository.avatarsBucket)
        .getPublicUrl(path);
    await supabase
        .from(Repository.profiles)
        .update({'avatar_url': url})
        .eq('id', uid);
    return url;
  }

  // ── Admin methods ──────────────────────────────────────────────────

  /// Returns all users with status = 'pending' (newest first)
  Future<List<UserModel>> fetchPendingUsers() async {
    final data = await supabase
        .from(Repository.profiles)
        .select()
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Streams pending users in real-time (newest first)
  Stream<List<UserModel>> streamPendingUsers() => supabase
      .from(Repository.profiles)
      .stream(primaryKey: ['id'])
      .eq('status', 'pending')
      .order('created_at', ascending: false)
      .map((d) {
        final list = d.map((e) => UserModel.fromMap(e)).toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });

  /// Streams all non-admin users (approved + rejected)
  Stream<List<UserModel>> streamAllGeneralUsers() => supabase
      .from(Repository.profiles)
      .stream(primaryKey: ['id'])
      .eq('is_admin', false)
      .order('created_at', ascending: false)
      .map((d) => d.map((e) => UserModel.fromMap(e)).toList());

  /// Paginated fetch of non-admin users with optional server-side ilike search.
  /// Page is 0-indexed; pageSize rows are returned per call.
  Future<List<UserModel>> fetchAllGeneralUsersPaged({
    required int page,
    int pageSize = 20,
    String? query,
  }) async {
    final offset = page * pageSize;
    final end = offset + pageSize - 1;
    final q = query?.trim();
    dynamic data;
    if (q != null && q.isNotEmpty) {
      data = await supabase
          .from(Repository.profiles)
          .select()
          .eq('is_admin', false)
          .or('name.ilike.%$q%,batch.ilike.%$q%,roll_id.ilike.%$q%')
          .order('created_at', ascending: false)
          .range(offset, end);
    } else {
      data = await supabase
          .from(Repository.profiles)
          .select()
          .eq('is_admin', false)
          .order('created_at', ascending: false)
          .range(offset, end);
    }
    return (data as List)
        .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Server-side ilike search over pending users (used when search bar is active, newest first).
  Future<List<UserModel>> fetchPendingUsersSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return fetchPendingUsers();
    final data = await supabase
        .from(Repository.profiles)
        .select()
        .eq('status', 'pending')
        .or('name.ilike.%$q%,batch.ilike.%$q%,roll_id.ilike.%$q%')
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approveUser(String uid) async {
    await supabase
        .from(Repository.profiles)
        .update({'status': 'approved'})
        .eq('id', uid);
  }

  Future<void> rejectUser(String uid) async {
    await supabase
        .from(Repository.profiles)
        .update({'status': 'rejected'})
        .eq('id', uid);
  }

  /// Deletes the user's profile row and all their posts.
  /// Their Supabase Auth account remains but they cannot log in.
  Future<void> deleteUser(String uid) async {
    // Delete their posts first
    await supabase.from(Repository.posts).delete().eq('author_id', uid);
    // Delete profile row
    await supabase.from(Repository.profiles).delete().eq('id', uid);
  }
}
