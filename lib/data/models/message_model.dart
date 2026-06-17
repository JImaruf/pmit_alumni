enum MsgType { text, image }

class MessageModel {
  final String id;
  final String chatId;
  final String senderId;
  final String? text;
  final String? imageUrl;
  final MsgType type;
  final DateTime sentAt;

  const MessageModel({
    required this.id, required this.chatId, required this.senderId,
    this.text, this.imageUrl, required this.type, required this.sentAt,
  });

  bool isMe(String uid) => senderId == uid;
  bool get isImage => type == MsgType.image;

  String get timeLabel {
    final d = DateTime.now().difference(sentAt);
    if (d.inDays == 0) return '${sentAt.hour.toString().padLeft(2,'0')}:${sentAt.minute.toString().padLeft(2,'0')}';
    if (d.inDays == 1) return 'Yesterday';
    return '${sentAt.day}/${sentAt.month}';
  }

  factory MessageModel.fromMap(Map<String, dynamic> m) => MessageModel(
    id:       m['id']        as String,
    chatId:   m['chat_id']   as String,
    senderId: m['sender_id'] as String,
    text:     m['text']      as String?,
    imageUrl: m['image_url'] as String?,
    type:     (m['type'] as String?) == 'image' ? MsgType.image : MsgType.text,
    sentAt:   DateTime.parse(m['sent_at'] as String),
  );
}

class ChatThread {
  final String id;
  final List<String> participantIds;
  final String? lastMessage;
  final String? lastSenderId;
  final DateTime? lastMessageAt;

  const ChatThread({
    required this.id, required this.participantIds,
    this.lastMessage, this.lastSenderId, this.lastMessageAt,
  });

  static String buildId(String a, String b) {
    final ids = [a, b]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  factory ChatThread.fromMap(Map<String, dynamic> m) => ChatThread(
    id:               m['id']              as String,
    participantIds:   List<String>.from(m['participant_ids'] as List? ?? []),
    lastMessage:      m['last_message']    as String?,
    lastSenderId:     m['last_sender_id']  as String?,
    lastMessageAt:    m['last_message_at'] != null
                          ? DateTime.parse(m['last_message_at'] as String) : null,
  );
}
