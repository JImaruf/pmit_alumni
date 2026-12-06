import 'package:hive_flutter/hive_flutter.dart';

/// Hive-backed local store tracking when the current user last viewed
/// each 1-on-1 chat thread so the inbox can show unread indicators.
class ChatReadService {
  ChatReadService._();

  static const String _boxName = 'chat_read_state';
  static Box? _box;

  static Future<void> init() async {
    if (!Hive.isBoxOpen(_boxName)) {
      _box = await Hive.openBox(_boxName);
    } else {
      _box = Hive.box(_boxName);
    }
  }

  static String _key(String myUid, String chatId) => '${myUid}_$chatId';

  /// Loads all stored `{chatId: lastSeenUtc}` entries for [myUid].
  static Map<String, DateTime> loadForUser(String myUid) {
    final box = _box;
    if (box == null) return {};
    final prefix = '${myUid}_';
    final result = <String, DateTime>{};
    for (final rawKey in box.keys) {
      if (rawKey is String && rawKey.startsWith(prefix)) {
        final chatId = rawKey.substring(prefix.length);
        final rawVal = box.get(rawKey);
        if (rawVal is String) {
          final parsed = DateTime.tryParse(rawVal);
          if (parsed != null) {
            result[chatId] = parsed.toUtc();
          }
        }
      }
    }
    return result;
  }

  /// Marks [chatId] as seen for [myUid], using the later of now or [messageTime]
  /// to remain immune to client/sender clock skew.
  static Future<DateTime> markSeen(
    String myUid,
    String chatId, {
    DateTime? messageTime,
  }) async {
    if (_box == null) await init();
    final nowUtc = DateTime.now().toUtc();
    DateTime effective = nowUtc;
    if (messageTime != null) {
      final msgUtc = messageTime.toUtc();
      if (msgUtc.isAfter(effective)) {
        effective = msgUtc;
      }
    }

    final k = _key(myUid, chatId);
    final prevRaw = _box?.get(k);
    if (prevRaw is String) {
      final prev = DateTime.tryParse(prevRaw)?.toUtc();
      if (prev != null && !effective.isAfter(prev)) {
        return prev;
      }
    }

    await _box?.put(k, effective.toIso8601String());
    return effective;
  }
}
