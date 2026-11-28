import 'package:hive_flutter/hive_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/feed/models/post_model.dart';
import '../../features/chats/models/chat_model.dart';

class OfflineCacheService {
  static final Box _box = Hive.box('settings');

  static void cachePosts(List<PostModel> posts) {
    try {
      final list = posts.map((p) {
        final json = p.toJson();
        if (json['createdAt'] is Timestamp) {
          json['createdAt'] = (json['createdAt'] as Timestamp).millisecondsSinceEpoch;
        }
        return json;
      }).toList();
      _box.put('cached_posts', list);
    } catch (_) {}
  }

  static List<PostModel> getCachedPosts() {
    try {
      final list = _box.get('cached_posts');
      if (list == null) return [];
      return (list as List).map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        if (map['createdAt'] is int) {
          map['createdAt'] = Timestamp.fromMillisecondsSinceEpoch(map['createdAt'] as int);
        }
        return PostModel.fromJson(map);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static void cacheChats(List<ChatModel> chats) {
    try {
      final list = chats.map((c) {
        final json = c.toJson();
        if (json['createdAt'] is Timestamp) {
          json['createdAt'] = (json['createdAt'] as Timestamp).millisecondsSinceEpoch;
        }
        if (json['updatedAt'] is Timestamp) {
          json['updatedAt'] = (json['updatedAt'] as Timestamp).millisecondsSinceEpoch;
        }
        if (json['lastMessage'] != null && json['lastMessage']['timestamp'] is Timestamp) {
          json['lastMessage']['timestamp'] = (json['lastMessage']['timestamp'] as Timestamp).millisecondsSinceEpoch;
        }
        return json;
      }).toList();
      _box.put('cached_chats', list);
    } catch (_) {}
  }

  static List<ChatModel> getCachedChats() {
    try {
      final list = _box.get('cached_chats');
      if (list == null) return [];
      return (list as List).map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        if (map['createdAt'] is int) {
          map['createdAt'] = Timestamp.fromMillisecondsSinceEpoch(map['createdAt'] as int);
        }
        if (map['updatedAt'] is int) {
          map['updatedAt'] = Timestamp.fromMillisecondsSinceEpoch(map['updatedAt'] as int);
        }
        if (map['lastMessage'] != null && map['lastMessage']['timestamp'] is int) {
          map['lastMessage']['timestamp'] = Timestamp.fromMillisecondsSinceEpoch(map['lastMessage']['timestamp'] as int);
        }
        return ChatModel.fromJson(map);
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
