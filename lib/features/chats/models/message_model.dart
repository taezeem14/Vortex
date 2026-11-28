import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String messageId;
  final String senderId;
  final String? text;
  final String? mediaURL;
  final String? mediaType;
  final String status;
  final String? replyTo;
  final Map<String, List<String>> reactions;
  final bool isDeleted;
  final bool isPinned;
  final DateTime? editedAt;
  final DateTime timestamp;

  MessageModel({
    required this.messageId,
    required this.senderId,
    this.text,
    this.mediaURL,
    this.mediaType,
    required this.status,
    this.replyTo,
    this.reactions = const {},
    this.isDeleted = false,
    this.isPinned = false,
    this.editedAt,
    required this.timestamp,
  });

  bool hasUserReacted(String uid, String emoji) {
    return reactions[emoji]?.contains(uid) ?? false;
  }

  String? userReaction(String uid) {
    for (final entry in reactions.entries) {
      if (entry.value.contains(uid)) return entry.key;
    }
    return null;
  }

  MessageModel copyWith({
    String? messageId,
    String? senderId,
    String? text,
    String? mediaURL,
    String? mediaType,
    String? status,
    String? replyTo,
    Map<String, List<String>>? reactions,
    bool? isDeleted,
    bool? isPinned,
    DateTime? editedAt,
    DateTime? timestamp,
  }) {
    return MessageModel(
      messageId: messageId ?? this.messageId,
      senderId: senderId ?? this.senderId,
      text: text ?? this.text,
      mediaURL: mediaURL ?? this.mediaURL,
      mediaType: mediaType ?? this.mediaType,
      status: status ?? this.status,
      replyTo: replyTo ?? this.replyTo,
      reactions: reactions ?? this.reactions,
      isDeleted: isDeleted ?? this.isDeleted,
      isPinned: isPinned ?? this.isPinned,
      editedAt: editedAt ?? this.editedAt,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'messageId': messageId,
      'senderId': senderId,
      'text': text,
      'mediaURL': mediaURL,
      'mediaType': mediaType,
      'status': status,
      'replyTo': replyTo,
      'reactions': reactions,
      'isDeleted': isDeleted,
      'isPinned': isPinned,
      'editedAt': editedAt != null ? Timestamp.fromDate(editedAt!) : null,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    DateTime? parseDateTimeNullable(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final reactionsMap = json['reactions'] != null 
        ? Map<String, dynamic>.from(json['reactions'])
        : <String, dynamic>{};
    
    final formattedReactions = <String, List<String>>{};
    reactionsMap.forEach((key, val) {
      if (val is List) {
        formattedReactions[key] = List<String>.from(val);
      }
    });

    return MessageModel(
      messageId: json['messageId'] ?? '',
      senderId: json['senderId'] ?? '',
      text: json['text'],
      mediaURL: json['mediaURL'],
      mediaType: json['mediaType'],
      status: json['status'] ?? 'sent',
      replyTo: json['replyTo'],
      reactions: formattedReactions,
      isDeleted: json['isDeleted'] ?? false,
      isPinned: json['isPinned'] ?? false,
      editedAt: parseDateTimeNullable(json['editedAt']),
      timestamp: parseDateTime(json['timestamp']),
    );
  }
}

