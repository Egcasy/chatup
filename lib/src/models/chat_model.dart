import 'package:cloud_firestore/cloud_firestore.dart';

class Chat {
  final String chatId;
  final List<String> participants;
  final String lastMessage;
  final String lastMessageType; // 'text', 'image', 'file'
  final DateTime updatedAt;

  Chat({
    required this.chatId,
    required this.participants,
    required this.lastMessage,
    required this.lastMessageType,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'chatId': chatId,
      'participants': participants,
      'lastMessage': lastMessage,
      'lastMessageType': lastMessageType,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory Chat.fromMap(Map<String, dynamic> map) {
    return Chat(
      chatId: map['chatId'] ?? '',
      participants: List<String>.from(map['participants'] ?? []),
      lastMessage: map['lastMessage'] ?? '',
      lastMessageType: map['lastMessageType'] ?? 'text',
      updatedAt: (map['updatedAt'] as Timestamp).toDate(),
    );
  }
}

class Message {
  final String messageId;
  final String senderId;
  final String type; // 'text', 'image', 'file'
  final String content;
  final DateTime timestamp;
  final String status; // 'sent', 'delivered', 'read'

  Message({
    required this.messageId,
    required this.senderId,
    required this.type,
    required this.content,
    required this.timestamp,
    required this.status,
  });

  Map<String, dynamic> toMap() {
    return {
      'messageId': messageId,
      'senderId': senderId,
      'type': type,
      'content': content,
      'timestamp': Timestamp.fromDate(timestamp),
      'status': status,
    };
  }

  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      messageId: map['messageId'] ?? '',
      senderId: map['senderId'] ?? '',
      type: map['type'] ?? 'text',
      content: map['content'] ?? '',
      timestamp: (map['timestamp'] as Timestamp).toDate(),
      status: map['status'] ?? 'sent',
    );
  }
}
