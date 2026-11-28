import 'package:cloud_firestore/cloud_firestore.dart';

class GroupSettings {
  final bool onlyAdminsCanMessage;
  final bool onlyAdminsCanEditInfo;

  GroupSettings({
    this.onlyAdminsCanMessage = false,
    this.onlyAdminsCanEditInfo = true,
  });

  GroupSettings copyWith({
    bool? onlyAdminsCanMessage,
    bool? onlyAdminsCanEditInfo,
  }) {
    return GroupSettings(
      onlyAdminsCanMessage: onlyAdminsCanMessage ?? this.onlyAdminsCanMessage,
      onlyAdminsCanEditInfo: onlyAdminsCanEditInfo ?? this.onlyAdminsCanEditInfo,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'onlyAdminsCanMessage': onlyAdminsCanMessage,
      'onlyAdminsCanEditInfo': onlyAdminsCanEditInfo,
    };
  }

  factory GroupSettings.fromJson(Map<String, dynamic> json) {
    return GroupSettings(
      onlyAdminsCanMessage: json['onlyAdminsCanMessage'] ?? false,
      onlyAdminsCanEditInfo: json['onlyAdminsCanEditInfo'] ?? true,
    );
  }
}

class GroupModel {
  final String groupId;
  final String name;
  final String description;
  final String? photoURL;
  final List<String> members;
  final List<String> admins;
  final String createdBy;
  final String inviteLink;
  final GroupSettings settings;
  final DateTime createdAt;

  GroupModel({
    required this.groupId,
    required this.name,
    required this.description,
    this.photoURL,
    required this.members,
    required this.admins,
    required this.createdBy,
    required this.inviteLink,
    required this.settings,
    required this.createdAt,
  });

  GroupModel copyWith({
    String? groupId,
    String? name,
    String? description,
    String? photoURL,
    List<String>? members,
    List<String>? admins,
    String? createdBy,
    String? inviteLink,
    GroupSettings? settings,
    DateTime? createdAt,
  }) {
    return GroupModel(
      groupId: groupId ?? this.groupId,
      name: name ?? this.name,
      description: description ?? this.description,
      photoURL: photoURL ?? this.photoURL,
      members: members ?? this.members,
      admins: admins ?? this.admins,
      createdBy: createdBy ?? this.createdBy,
      inviteLink: inviteLink ?? this.inviteLink,
      settings: settings ?? this.settings,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'groupId': groupId,
      'name': name,
      'description': description,
      'photoURL': photoURL,
      'members': members,
      'admins': admins,
      'createdBy': createdBy,
      'inviteLink': inviteLink,
      'settings': settings.toJson(),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory GroupModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return GroupModel(
      groupId: json['groupId'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      photoURL: json['photoURL'],
      members: List<String>.from(json['members'] ?? []),
      admins: List<String>.from(json['admins'] ?? []),
      createdBy: json['createdBy'] ?? '',
      inviteLink: json['inviteLink'] ?? '',
      settings: GroupSettings.fromJson(Map<String, dynamic>.from(json['settings'] ?? {})),
      createdAt: parseDateTime(json['createdAt']),
    );
  }
}
