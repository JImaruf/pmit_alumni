import 'package:flutter/material.dart';
import 'package:pmit_alumni/core/helper/pmit_batch_helper.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';

enum MsgType { text, image }

String formatChatTimeLabel(DateTime sentAt) {
  final local = sentAt.toLocal();
  final period = local.hour >= 12 ? 'PM' : 'AM';
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute $period';
}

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

  String get timeLabel => formatChatTimeLabel(sentAt);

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
                          ? DateTime.parse(m['last_message_at'].toString()) : null,
  );
}

class BatchGroup {
  final String id;
  final String batch;
  final String name;
  final String? lastMessage;
  final String? lastSenderId;
  final String? lastSenderName;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  const BatchGroup({
    required this.id,
    required this.batch,
    required this.name,
    this.lastMessage,
    this.lastSenderId,
    this.lastSenderName,
    this.lastMessageAt,
    required this.createdAt,
  });

  String get displayName => PmitBatchHelper.formatGroupName(batch);

  factory BatchGroup.fromMap(Map<String, dynamic> m) {
    final batch = (m['batch'] as String?) ?? '';
    return BatchGroup(
      id: m['id'] as String,
      batch: batch,
      name: (m['name'] as String?) ?? PmitBatchHelper.formatGroupName(batch),
      lastMessage: m['last_message'] as String?,
      lastSenderId: m['last_sender_id'] as String?,
      lastSenderName: m['last_sender_name'] as String?,
      lastMessageAt: m['last_message_at'] != null
          ? DateTime.parse(m['last_message_at'].toString())
          : null,
      createdAt: m['created_at'] != null
          ? DateTime.parse(m['created_at'].toString())
          : DateTime.now(),
    );
  }
}

class BatchGroupMessage {
  final String id;
  final String groupId;
  final String senderId;
  final String senderName;
  final String? senderAvatarUrl;
  final int senderColorIndex;
  final String? text;
  final String? imageUrl;
  final MsgType type;
  final DateTime sentAt;

  const BatchGroupMessage({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.senderName,
    this.senderAvatarUrl,
    this.senderColorIndex = 3,
    this.text,
    this.imageUrl,
    required this.type,
    required this.sentAt,
  });

  bool isMe(String uid) => senderId == uid;
  bool get isImage => type == MsgType.image;
  String get timeLabel => formatChatTimeLabel(sentAt);

  Color get senderColor =>
      AppColors.avatarColors[senderColorIndex % AppColors.avatarColors.length];

  String get senderInitials {
    final trimmed = senderName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    return parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : trimmed.substring(0, trimmed.length.clamp(0, 2)).toUpperCase();
  }

  BatchGroupMessage copyWith({
    String? senderName,
    String? senderAvatarUrl,
    int? senderColorIndex,
  }) => BatchGroupMessage(
    id: id,
    groupId: groupId,
    senderId: senderId,
    senderName: senderName ?? this.senderName,
    senderAvatarUrl: senderAvatarUrl ?? this.senderAvatarUrl,
    senderColorIndex: senderColorIndex ?? this.senderColorIndex,
    text: text,
    imageUrl: imageUrl,
    type: type,
    sentAt: sentAt,
  );

  factory BatchGroupMessage.fromMap(Map<String, dynamic> m) => BatchGroupMessage(
    id: m['id'] as String,
    groupId: m['group_id'] as String,
    senderId: m['sender_id'] as String,
    senderName: (m['sender_name'] as String?) ?? 'Alumni',
    senderAvatarUrl: m['sender_avatar_url'] as String?,
    senderColorIndex: (m['sender_color_index'] as int?) ?? 3,
    text: m['text'] as String?,
    imageUrl: m['image_url'] as String?,
    type: (m['type'] as String?) == 'image' ? MsgType.image : MsgType.text,
    sentAt: DateTime.parse(m['sent_at'] as String),
  );
}
