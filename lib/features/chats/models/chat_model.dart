import 'package:cloud_firestore/cloud_firestore.dart';

class LastMessageModel {
  final String text;
  final String senderId;
  final DateTime? timestamp;
  final String type;

  LastMessageModel({
    required this.text,
    required this.senderId,
    this.timestamp,
    required this.type,
  });

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'senderId': senderId,
      'timestamp': timestamp != null ? Timestamp.fromDate(timestamp!) : null,
      'type': type,
    };
  }

  factory LastMessageModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    return LastMessageModel(
      text: json['text'] ?? '',
      senderId: json['senderId'] ?? '',
      timestamp: parseDateTime(json['timestamp']),
      type: json['type'] ?? 'text',
    );
  }
}

class PinnedMessageModel {
  final String messageId;
  final String text;
  final String senderId;
  final String? senderName;
  final String? mediaType;
  final DateTime pinnedAt;
  final String pinnedBy;

  PinnedMessageModel({
    required this.messageId,
    required this.text,
    required this.senderId,
    this.senderName,
    this.mediaType,
    required this.pinnedAt,
    required this.pinnedBy,
  });

  Map<String, dynamic> toJson() {
    return {
      'messageId': messageId,
      'text': text,
      'senderId': senderId,
      'senderName': senderName,
      'mediaType': mediaType,
      'pinnedAt': Timestamp.fromDate(pinnedAt),
      'pinnedBy': pinnedBy,
    };
  }

  factory PinnedMessageModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return PinnedMessageModel(
      messageId: json['messageId'] ?? '',
      text: json['text'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'],
      mediaType: json['mediaType'],
      pinnedAt: parseDate(json['pinnedAt']),
      pinnedBy: json['pinnedBy'] ?? '',
    );
  }
}

class ChatModel {
  final String chatId;
  final String type;
  final List<String> participants;
  final LastMessageModel? lastMessage;
  final PinnedMessageModel? pinnedMessage;
  final Map<String, int> unreadCount;
  final String themeKey;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ChatModel({
    required this.chatId,
    required this.type,
    required this.participants,
    this.lastMessage,
    this.pinnedMessage,
    this.unreadCount = const {},
    this.themeKey = 'default',
    this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'chatId': chatId,
      'type': type,
      'participants': participants,
      'lastMessage': lastMessage?.toJson(),
      'pinnedMessage': pinnedMessage?.toJson(),
      'unreadCount': unreadCount,
      'themeKey': themeKey,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }

  factory ChatModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final rawUnread = json['unreadCount'];
    final safeUnread = <String, int>{};
    if (rawUnread is Map) {
      rawUnread.forEach((k, v) {
        if (k != null && v is num) {
          safeUnread[k.toString()] = v.toInt();
        }
      });
    }

    return ChatModel(
      chatId: json['chatId'] ?? '',
      type: json['type'] ?? 'direct',
      participants: List<String>.from(json['participants'] ?? []),
      lastMessage: json['lastMessage'] != null
          ? LastMessageModel.fromJson(Map<String, dynamic>.from(json['lastMessage']))
          : null,
      pinnedMessage: json['pinnedMessage'] != null
          ? PinnedMessageModel.fromJson(Map<String, dynamic>.from(json['pinnedMessage']))
          : null,
      unreadCount: safeUnread,
      themeKey: json['themeKey']?.toString() ?? 'default',
      createdAt: parseDateTime(json['createdAt']),
      updatedAt: parseDateTime(json['updatedAt']),
    );
  }
}
