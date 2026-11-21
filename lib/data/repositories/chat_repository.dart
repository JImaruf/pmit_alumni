import 'dart:developer';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:pmit_alumni/core/constants/app_constants.dart';
import 'package:pmit_alumni/core/utils/utils.dart';
import 'package:pmit_alumni/data/models/message_model.dart';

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
}
