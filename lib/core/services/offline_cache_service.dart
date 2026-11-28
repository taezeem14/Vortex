import 'package:hive_flutter/hive_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/feed/models/post_model.dart';
import '../../features/chats/models/chat_model.dart';

class OfflineCacheService {
  static Box? get _box => Hive.isBoxOpen('settings') ? Hive.box('settings') : null;

  static void cachePosts(List<PostModel> posts) {
    try {
      final box = _box;
      if (box == null) return;
      final list = posts.take(15).map((p) {
        final json = Map<String, dynamic>.from(p.toJson());
        if (json['createdAt'] is Timestamp) {
          json['createdAt'] = (json['createdAt'] as Timestamp).millisecondsSinceEpoch;
        }
        return json;
      }).toList();
      box.put('cached_posts', list);
    } catch (_) {}
  }

  static List<PostModel> getCachedPosts() {
    try {
      final box = _box;
      if (box == null) return [];
      final list = box.get('cached_posts');
      if (list is! List) return [];
      return list.whereType<Map>().map((item) {
        final map = Map<String, dynamic>.from(item);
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
      final box = _box;
      if (box == null) return;
      final list = chats.map((c) {
        final json = Map<String, dynamic>.from(c.toJson());
        if (json['createdAt'] is Timestamp) {
          json['createdAt'] = (json['createdAt'] as Timestamp).millisecondsSinceEpoch;
        }
        if (json['updatedAt'] is Timestamp) {
          json['updatedAt'] = (json['updatedAt'] as Timestamp).millisecondsSinceEpoch;
        }
        if (json['lastMessage'] is Map) {
          final lm = Map<String, dynamic>.from(json['lastMessage'] as Map);
          if (lm['timestamp'] is Timestamp) {
            lm['timestamp'] = (lm['timestamp'] as Timestamp).millisecondsSinceEpoch;
          }
          json['lastMessage'] = lm;
        }
        if (json['pinnedMessage'] is Map) {
          final pm = Map<String, dynamic>.from(json['pinnedMessage'] as Map);
          if (pm['pinnedAt'] is Timestamp) {
            pm['pinnedAt'] = (pm['pinnedAt'] as Timestamp).millisecondsSinceEpoch;
          }
          json['pinnedMessage'] = pm;
        }
        return json;
      }).toList();
      box.put('cached_chats', list);
    } catch (_) {}
  }

  static List<ChatModel> getCachedChats() {
    try {
      final box = _box;
      if (box == null) return [];
      final list = box.get('cached_chats');
      if (list is! List) return [];
      return list.whereType<Map>().map((item) {
        final map = Map<String, dynamic>.from(item);
        if (map['createdAt'] is int) {
          map['createdAt'] = Timestamp.fromMillisecondsSinceEpoch(map['createdAt'] as int);
        }
        if (map['updatedAt'] is int) {
          map['updatedAt'] = Timestamp.fromMillisecondsSinceEpoch(map['updatedAt'] as int);
        }
        if (map['lastMessage'] is Map) {
          final lm = Map<String, dynamic>.from(map['lastMessage'] as Map);
          if (lm['timestamp'] is int) {
            lm['timestamp'] = Timestamp.fromMillisecondsSinceEpoch(lm['timestamp'] as int);
          }
          map['lastMessage'] = lm;
        }
        if (map['pinnedMessage'] is Map) {
          final pm = Map<String, dynamic>.from(map['pinnedMessage'] as Map);
          if (pm['pinnedAt'] is int) {
            pm['pinnedAt'] = Timestamp.fromMillisecondsSinceEpoch(pm['pinnedAt'] as int);
          }
          map['pinnedMessage'] = pm;
        }
        if (map['unreadCount'] is Map) {
          map['unreadCount'] = Map<String, dynamic>.from(map['unreadCount'] as Map);
        }
        return ChatModel.fromJson(map);
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
