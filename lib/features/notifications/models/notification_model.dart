import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String notificationId;
  final String senderId;
  final String senderName;
  final String senderPhoto;
  final String receiverId;
  final String type; // 'like', 'comment', 'follow', 'message', 'group_invite'
  final String? postId;
  final String? chatId;
  final String message;
  final bool isRead;
  final DateTime timestamp;

  NotificationModel({
    required this.notificationId,
    required this.senderId,
    required this.senderName,
    required this.senderPhoto,
    required this.receiverId,
    required this.type,
    this.postId,
    this.chatId,
    required this.message,
    this.isRead = false,
    required this.timestamp,
  });

  NotificationModel copyWith({
    String? notificationId,
    String? senderId,
    String? senderName,
    String? senderPhoto,
    String? receiverId,
    String? type,
    String? postId,
    String? chatId,
    String? message,
    bool? isRead,
    DateTime? timestamp,
  }) {
    return NotificationModel(
      notificationId: notificationId ?? this.notificationId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderPhoto: senderPhoto ?? this.senderPhoto,
      receiverId: receiverId ?? this.receiverId,
      type: type ?? this.type,
      postId: postId ?? this.postId,
      chatId: chatId ?? this.chatId,
      message: message ?? this.message,
      isRead: isRead ?? this.isRead,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'notificationId': notificationId,
      'senderId': senderId,
      'senderName': senderName,
      'senderPhoto': senderPhoto,
      'receiverId': receiverId,
      'type': type,
      'postId': postId,
      'chatId': chatId,
      'message': message,
      'isRead': isRead,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return NotificationModel(
      notificationId: json['notificationId'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? '',
      senderPhoto: json['senderPhoto'] ?? '',
      receiverId: json['receiverId'] ?? '',
      type: json['type'] ?? '',
      postId: json['postId'],
      chatId: json['chatId'],
      message: json['message'] ?? '',
      isRead: json['isRead'] ?? false,
      timestamp: parseDateTime(json['timestamp']),
    );
  }
}
