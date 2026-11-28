import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';

class NotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> init(String userId) async {
    try {
      // Request permissions
      NotificationSettings settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('User granted notification permissions');
        
        // Get the token
        String? token;
        if (kIsWeb) {
          // On Web, you can optionally pass a vapidKey
          // token = await _fcm.getToken(vapidKey: 'YOUR_VAPID_KEY');
          token = await _fcm.getToken();
        } else {
          token = await _fcm.getToken();
        }

        if (token != null) {
          await _saveTokenToUser(userId, token);
        }

        // Listen for token refresh
        _fcm.onTokenRefresh.listen((newToken) {
          _saveTokenToUser(userId, newToken);
        });
      }
    } catch (e) {
      debugPrint('Error initializing FCM: $e');
    }
  }

  Future<void> _saveTokenToUser(String userId, String token) async {
    try {
      await _firestore
          .collection(FirestoreCollections.users)
          .doc(userId)
          .update({'fcmToken': token});
    } catch (e) {
      debugPrint('Error saving FCM token: $e');
    }
  }
}
