import 'dart:developer';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:pmit_alumni/core/constants/app_constants.dart';
import 'package:pmit_alumni/core/utils/utils.dart';
import 'package:pmit_alumni/data/models/message_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';

class ChatRepository {
  static String chatId(String a, String b) => ChatThread.buildId(a, b);

  /// Find an existing thread ID between users a and b.
  /// Checks for active conversations ordered by latest message.
  Future<String?> findThreadId(String a, String b) async {
    try {
      final data = await supabase
          .from(Repository.chats)
          .select('id, participant_ids, last_message_at')
          .contains('participant_ids', [a, b])
          .order('last_message_at', ascending: false, nullsFirst: false);
      if (data is List && data.isNotEmpty) {
        return (data.first as Map<String, dynamic>)['id'] as String;
      }
    } catch (e) {
      log('ChatRepository.findThreadId contains error: $e');
    }

    try {
      final data = await supabase
          .from(Repository.chats)
          .select('id, participant_ids, last_message_at')
          .order('last_message_at', ascending: false, nullsFirst: false);
      if (data is List) {
        for (final row in data.cast<Map<String, dynamic>>()) {
          final pids = List<String>.from(row['participant_ids'] as List? ?? []);
          if (pids.contains(a) && pids.contains(b)) {
            return row['id'] as String;
          }
        }
      }
    } catch (e) {
      log('ChatRepository.findThreadId fallback error: $e');
    }
    return null;
  }

  Future<String> getOrCreateThreadId(String a, String b) async {
    final existing = await findThreadId(a, b);
    if (existing != null) {
      log(
        'ChatRepository.getOrCreateThreadId found existing thread id=$existing for users $a, $b',
      );
      return existing;
    }
    final cid = const Uuid().v4();
    log(
      'ChatRepository.getOrCreateThreadId creating new thread id=$cid for users $a, $b',
    );
    await supabase.from(Repository.chats).insert({
      'id': cid,
      'participant_ids': [a, b],
    });
    return cid;
  }

  Future<void> _ensureThread(String cid, String a, String b) async {
    await supabase.from(Repository.chats).upsert({
      'id': cid,
      'participant_ids': [a, b],
    }, onConflict: 'id');
  }

  Stream<List<MessageModel>> streamMessages(String cid) => supabase
      .from(Repository.messages)
      .stream(primaryKey: ['id'])
      .eq('chat_id', cid)
      .order('sent_at', ascending: true)
      .map((d) => d.map((e) => MessageModel.fromMap(e)).toList());

  Stream<List<ChatThread>> streamThreads(String uid) => supabase
      .from(Repository.chats)
      .stream(primaryKey: ['id'])
      .order('last_message_at', ascending: false)
      .map(
        (d) {
          final list = d
              .map((e) => ChatThread.fromMap(e))
              .where((t) => t.participantIds.contains(uid))
              .toList();
          list.sort((a, b) {
            if (a.lastMessageAt == null && b.lastMessageAt == null) return 0;
            if (a.lastMessageAt == null) return 1;
            if (b.lastMessageAt == null) return -1;
            return b.lastMessageAt!.compareTo(a.lastMessageAt!);
          });
          return list;
        },
      );

  Future<String> sendText({
    String? cid,
    required String senderId,
    required String otherUid,
    required String text,
  }) async {
    final finalCid = cid ?? await getOrCreateThreadId(senderId, otherUid);
    log(
      'ChatRepository.sendText using cid=$finalCid senderId=$senderId otherUid=$otherUid text="${text.trim()}"',
    );
    await _ensureThread(finalCid, senderId, otherUid);
    await supabase.from(Repository.messages).insert({
      'chat_id': finalCid,
      'sender_id': senderId,
      'text': text.trim(),
      'type': 'text',
    });
    await _updatePreview(cid: finalCid, senderId: senderId, last: text.trim());
    return finalCid;
  }

  Future<String> sendImage({
    String? cid,
    required String senderId,
    required String otherUid,
    required File file,
  }) async {
    final finalCid = cid ?? await getOrCreateThreadId(senderId, otherUid);
    log(
      'ChatRepository.sendImage using cid=$finalCid senderId=$senderId otherUid=$otherUid file=${file.path}',
    );
    await _ensureThread(finalCid, senderId, otherUid);
    final url = await _uploadChatImage(finalCid, file);
    await supabase.from(Repository.messages).insert({
      'chat_id': finalCid,
      'sender_id': senderId,
      'image_url': url,
      'type': 'image',
    });
    await _updatePreview(cid: finalCid, senderId: senderId, last: '📷 Photo');
    return finalCid;
  }

  Future<void> _updatePreview({
    required String cid,
    required String senderId,
    required String last,
  }) async {
    await supabase
        .from(Repository.chats)
        .update({
          'last_message': last,
          'last_sender_id': senderId,
          'last_message_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', cid);
  }

  Future<String> _uploadChatImage(String cid, File file) async {
    final ext = p.extension(file.path).replaceFirst('.', '').toLowerCase();
    final name = '${const Uuid().v4()}.${ext.isEmpty ? "jpg" : ext}';
    final path = 'chats/$cid/$name';
    await supabase.storage
        .from(Repository.chatImagesBucket)
        .upload(path, file, fileOptions: const FileOptions(upsert: false));
    return supabase.storage
        .from(Repository.chatImagesBucket)
        .getPublicUrl(path);
  }

  // ── Batch Group Messaging ─────────────────────────────────────────

  /// Ensures the authenticated approved user's batch group exists and returns it.
  Future<BatchGroup?> ensureMyBatchGroup(String batch) async {
    try {
      final res = await supabase.rpc('ensure_my_batch_group');
      if (res is List && res.isNotEmpty) {
        return BatchGroup.fromMap(res.first as Map<String, dynamic>);
      }
      if (res is Map<String, dynamic>) {
        return BatchGroup.fromMap(res);
      }
    } catch (e) {
      log('ChatRepository.ensureMyBatchGroup rpc error: $e');
    }

    final row = await supabase
        .from(Repository.batchGroups)
        .select()
        .eq('batch', batch)
        .maybeSingle();
    if (row == null) return null;
    return BatchGroup.fromMap(row);
  }

  /// Streams the batch group metadata (preview, last message, timestamp) in real time.
  Stream<BatchGroup?> streamBatchGroup(String batch) => supabase
      .from(Repository.batchGroups)
      .stream(primaryKey: ['id'])
      .eq('batch', batch)
      .map((rows) => rows.isEmpty ? null : BatchGroup.fromMap(rows.first));

  /// Streams the latest messages for a batch group in real time (newest first).
  Stream<List<BatchGroupMessage>> streamLatestBatchMessages(
    String groupId, {
    int limit = 40,
  }) =>
      supabase
          .from(Repository.batchGroupMessages)
          .stream(primaryKey: ['id'])
          .eq('group_id', groupId)
          .order('sent_at', ascending: false)
          .limit(limit)
          .map(
            (rows) => rows.map((e) => BatchGroupMessage.fromMap(e)).toList(),
          );

  /// Fetches older messages prior to [beforeSentAt] for paginated scrolling.
  Future<List<BatchGroupMessage>> fetchOlderBatchMessages(
    String groupId, {
    required DateTime beforeSentAt,
    int limit = 30,
  }) async {
    final rows = await supabase
        .from(Repository.batchGroupMessages)
        .select()
        .eq('group_id', groupId)
        .lt('sent_at', beforeSentAt.toUtc().toIso8601String())
        .order('sent_at', ascending: false)
        .limit(limit);
    return (rows as List)
        .map((e) => BatchGroupMessage.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Sends a text message to a batch group.
  Future<void> sendBatchText({
    required String groupId,
    required UserModel sender,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await supabase.from(Repository.batchGroupMessages).insert({
      'group_id': groupId,
      'sender_id': sender.id,
      'sender_name': sender.name,
      'sender_avatar_url': sender.avatarUrl,
      'sender_color_index': sender.colorIndex,
      'text': trimmed,
      'type': 'text',
    });
  }

  /// Uploads an image and sends an image message to a batch group.
  Future<void> sendBatchImage({
    required String groupId,
    required UserModel sender,
    required File file,
  }) async {
    final url = await _uploadChatImage('group_$groupId', file);
    await supabase.from(Repository.batchGroupMessages).insert({
      'group_id': groupId,
      'sender_id': sender.id,
      'sender_name': sender.name,
      'sender_avatar_url': sender.avatarUrl,
      'sender_color_index': sender.colorIndex,
      'image_url': url,
      'type': 'image',
    });
  }

  /// Streams the current user's last read timestamp for a batch group.
  Stream<DateTime?> streamBatchGroupLastRead(String groupId, String userId) =>
      supabase
          .from(Repository.batchGroupReads)
          .stream(primaryKey: ['id'])
          .eq('user_id', userId)
          .map((rows) {
            for (final r in rows) {
              if (r['group_id'] == groupId && r['last_read_at'] != null) {
                return DateTime.parse(r['last_read_at'].toString());
              }
            }
            return null;
          });

  /// Marks all current messages in the batch group as read for [userId].
  Future<void> markBatchGroupRead(String groupId, String userId) async {
    try {
      await supabase.from(Repository.batchGroupReads).upsert({
        'group_id': groupId,
        'user_id': userId,
        'last_read_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'group_id,user_id');
    } catch (e) {
      log('ChatRepository.markBatchGroupRead error: $e');
    }
  }

  /// Counts unread messages sent by other batch members since [lastReadAt] (capped at 100).
  Future<int> fetchBatchGroupUnreadCount({
    required String groupId,
    required String myUid,
    DateTime? lastReadAt,
  }) async {
    try {
      var query = supabase
          .from(Repository.batchGroupMessages)
          .select('id')
          .eq('group_id', groupId)
          .neq('sender_id', myUid);

      if (lastReadAt != null) {
        query = query.gt('sent_at', lastReadAt.toUtc().toIso8601String());
      }

      final rows = await query.limit(100);
      return (rows as List).length;
    } catch (e) {
      log('ChatRepository.fetchBatchGroupUnreadCount error: $e');
      return 0;
    }
  }

  /// Fetches approved alumni belonging to [batch].
  Future<List<UserModel>> fetchBatchMembers(String batch) async {
    final rows = await supabase
        .from(Repository.profiles)
        .select()
        .eq('status', 'approved')
        .eq('batch', batch)
        .order('name', ascending: true);
    return (rows as List)
        .map((e) => UserModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }
}
