import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/utils.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';

class PostRepository {
  // ── Create post ───────────────────────────────────────────

  Future<void> createPost({
    required UserModel author,
    String? content,
    File? imageFile,
  }) async {
    String? imageUrl;
    if (imageFile != null) {
      imageUrl = await _uploadPostImage(author.id, imageFile);
    }
    await supabase.from(Repository.posts).insert({
      'author_id': author.id,
      'author_name': author.name,
      'author_batch': author.batch,
      'author_avatar_url': author.avatarUrl,
      'author_color_index': author.colorIndex,
      'content': content?.trim().isEmpty == true ? null : content?.trim(),
      'image_url': imageUrl,
      'like_count': 0,
      'comment_count': 0,
    });
  }

  // ── Stream posts feed ─────────────────────────────────────

  Stream<List<PostModel>> streamPosts(String myUid) {
    return supabase
        .from(Repository.posts)
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .asyncMap((data) async {
          // Fetch which posts this user liked
          final likedRes = await supabase
              .from(Repository.likes)
              .select('post_id')
              .eq('user_id', myUid);
          final likedIds = (likedRes as List)
              .map((e) => e['post_id'] as String)
              .toSet();
          return data
              .map(
                (m) => PostModel.fromMap(m, liked: likedIds.contains(m['id'])),
              )
              .toList();
        });
  }

  /// Paginated fetch with optional server-side ilike search by author name / batch.
  Future<List<PostModel>> fetchPostsPaged({
    required String myUid,
    required int page,
    int pageSize = 20,
    String? query,
  }) async {
    final offset = page * pageSize;
    final end = offset + pageSize - 1;
    final q = query?.trim();
    dynamic data;
    if (q != null && q.isNotEmpty) {
      // Find any users whose roll_id matches the query
      final matchedUsersRes = await supabase
          .from(Repository.profiles)
          .select('id')
          .ilike('roll_id', '%$q%');

      final matchedUserIds = (matchedUsersRes as List)
          .map((e) => e['id'] as String)
          .toList();
      String orQuery = 'author_name.ilike.%$q%,author_batch.ilike.%$q%';

      if (matchedUserIds.isNotEmpty) {
        final idsStr = matchedUserIds.join(',');
        orQuery += ',author_id.in.($idsStr)';
      }

      data = await supabase
          .from(Repository.posts)
          .select()
          .or(orQuery)
          .order('created_at', ascending: false)
          .range(offset, end);
    } else {
      data = await supabase
          .from(Repository.posts)
          .select()
          .order('created_at', ascending: false)
          .range(offset, end);
    }
    final rows = data as List;
    if (rows.isEmpty) return [];
    // Only fetch likes for the posts on this page
    final ids = rows.map((e) => e['id'] as String).toList();
    final likedRes = await supabase
        .from(Repository.likes)
        .select('post_id')
        .eq('user_id', myUid)
        .inFilter('post_id', ids);
    final likedIds = (likedRes as List)
        .map((e) => e['post_id'] as String)
        .toSet();
    return rows
        .map((m) => PostModel.fromMap(m, liked: likedIds.contains(m['id'])))
        .toList();
  }

  // ── Toggle like ───────────────────────────────────────────

  Future<void> toggleLike({
    required String postId,
    required String userId,
    required bool isLiked,
  }) async {
    if (isLiked) {
      await supabase
          .from(Repository.likes)
          .delete()
          .eq('post_id', postId)
          .eq('user_id', userId);
    } else {
      await supabase.from(Repository.likes).upsert({
        'post_id': postId,
        'user_id': userId,
      });
    }

    await _refreshLikeCount(postId);
  }
  // Future<void> toggleLike({required String postId, required String userId, required bool isLiked}) async {
  //   if (isLiked) {
  //     // Unlike
  //     await supabase.from(K.likes).delete()
  //         .eq('post_id', postId).eq('user_id', userId);
  //     await supabase.from(K.posts).update({'like_count': supabase.rpc('decrement')})
  //         .eq('id', postId);
  //     // Use raw SQL via rpc or just refresh count:
  //     await _refreshLikeCount(postId);
  //   } else {
  //     // Like
  //     await supabase.from(K.likes).upsert({'post_id': postId, 'user_id': userId});
  //     await _refreshLikeCount(postId);
  //   }
  // }

  Future<void> _refreshLikeCount(String postId) async {
    final res = await supabase
        .from(Repository.likes)
        .select('post_id')
        .eq('post_id', postId);
    final count = (res as List).length;
    await supabase
        .from(Repository.posts)
        .update({'like_count': count})
        .eq('id', postId);
  }

  // ── Fetch who liked a post ────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchLikers(String postId) async {
    final res = await supabase
        .from(Repository.likes)
        .select('user_id, profiles(id, name, batch, avatar_url, color_index)')
        .eq('post_id', postId);
    return List<Map<String, dynamic>>.from(res as List);
  }

  // ── Comments ──────────────────────────────────────────────

  Future<List<CommentModel>> fetchComments(String postId) async {
    final res = await supabase
        .from(Repository.comments)
        .select()
        .eq('post_id', postId)
        .order('created_at', ascending: true);
    return (res as List)
        .map((e) => CommentModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Stream<List<CommentModel>> streamComments(String postId) {
    return supabase
        .from(Repository.comments)
        .stream(primaryKey: ['id'])
        .eq('post_id', postId)
        .order('created_at', ascending: true)
        .map((d) => d.map((e) => CommentModel.fromMap(e)).toList());
  }

  Future<void> addComment({
    required String postId,
    required UserModel author,
    required String content,
  }) async {
    await supabase.from(Repository.comments).insert({
      'post_id': postId,
      'author_id': author.id,
      'author_name': author.name,
      'author_batch': author.batch,
      'author_avatar_url': author.avatarUrl,
      'author_color_index': author.colorIndex,
      'content': content.trim(),
    });
    // Update comment count
    final res = await supabase
        .from(Repository.comments)
        .select('id')
        .eq('post_id', postId);
    final count = (res as List).length;
    await supabase
        .from(Repository.posts)
        .update({'comment_count': count})
        .eq('id', postId);
  }

  // ── Delete post (Admin) ───────────────────────────────────

  Future<void> deletePost(String postId) async {
    await supabase.from(Repository.comments).delete().eq('post_id', postId);
    await supabase.from(Repository.likes).delete().eq('post_id', postId);
    await supabase.from(Repository.posts).delete().eq('id', postId);
  }

  // ── Upload post image ─────────────────────────────────────

  Future<String> _uploadPostImage(String userId, File file) async {
    final ext = p.extension(file.path).replaceFirst('.', '').toLowerCase();
    final name = '${const Uuid().v4()}.${ext.isEmpty ? "jpg" : ext}';
    final path = 'posts/$userId/$name';
    await supabase.storage
        .from(Repository.postImagesBucket)
        .upload(path, file, fileOptions: const FileOptions(upsert: false));
    return supabase.storage
        .from(Repository.postImagesBucket)
        .getPublicUrl(path);
  }
}
