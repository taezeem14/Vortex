import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../profile/models/user_model.dart';

class AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  static const String _googleWebClientId =
      '691226315511-3dmo6mdmvngr6k2fv76vn1r8us1pnq8f.apps.googleusercontent.com';

  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(
              scopes: ['email', 'profile'],
              serverClientId: _googleWebClientId,
            );

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserModel?> getCurrentUserDoc() async {
    final user = currentUser;
    if (user == null) return null;
    return getUserDoc(user.uid);
  }

  Future<UserModel?> getUserDoc(String uid) async {
    final doc = await _firestore.collection(FirestoreCollections.users).doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromJson(doc.data()!);
  }

  Stream<UserModel?> getUserStream(String uid) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists && doc.data() != null ? UserModel.fromJson(doc.data()!) : null);
  }

  Future<UserCredential?> signInWithGoogle() async {
    try {
      UserCredential userCredential;
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile');
        userCredential = await _auth.signInWithPopup(provider);
      } else {
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final OAuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        userCredential = await _auth.signInWithCredential(credential);
      }

      final User? user = userCredential.user;
      if (user != null) {
        await _createOrUpdateUserDoc(user);
      }

      return userCredential;
    } catch (e) {
      rethrow;
    }
  }

  Future<UserCredential> signInWithEmailPassword(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
      if (credential.user != null) {
        await _createOrUpdateUserDoc(credential.user!);
      }
      return credential;
    } catch (e) {
      rethrow;
    }
  }

  Future<UserCredential> signUpWithEmailPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(displayName);
        await _createOrUpdateUserDoc(user, explicitDisplayName: displayName);
      }
      return credential;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _createOrUpdateUserDoc(User user, {String? explicitDisplayName}) async {
    final docRef = _firestore.collection(FirestoreCollections.users).doc(user.uid);
    final doc = await docRef.get();

    final String name = explicitDisplayName ?? user.displayName ?? 'User';
    final String email = user.email ?? '';
    final String photo = user.photoURL ?? '';

    if (!doc.exists) {
      final newUser = UserModel(
        uid: user.uid,
        displayName: name,
        email: email,
        photoURL: photo,
        username: '',
        bio: '',
        isOnline: true,
        lastSeen: DateTime.now(),
        createdAt: DateTime.now(),
        followers: [],
        following: [],
        postsCount: 0,
        hasSetupUsername: false,
      );
      await docRef.set(newUser.toJson());
    } else {
      // Existing users signing back in already have an account; mark hasSetupUsername
      // true whenever they already have a non-empty username.
      final data = doc.data();
      final existingUsername = (data?['username'] ?? '').toString().trim();
      final Map<String, dynamic> updateFields = {
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
      };
      if (existingUsername.isNotEmpty && data?['hasSetupUsername'] != true) {
        updateFields['hasSetupUsername'] = true;
      }
      await docRef.update(updateFields);
    }
  }

  Future<String> suggestAvailableUsername(String displayName, String email) async {
    String base = '';
    if (displayName.isNotEmpty) {
      base = displayName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
    }
    if (base.isEmpty && email.isNotEmpty) {
      base = email.split('@')[0].replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
    }
    if (base.length < 3) {
      base = '${base}user';
    }
    if (base == 'taezeem') {
      base = 'taezeem1';
    }

    if (base.length > 12) {
      base = base.substring(0, 12);
    }

    String username = base;
    int counter = 1;
    bool unique = false;

    while (!unique) {
      final query = await _firestore
          .collection(FirestoreCollections.users)
          .where('username', isEqualTo: username)
          .limit(1)
          .get();

      if (query.docs.isEmpty && username != 'taezeem') {
        unique = true;
      } else {
        username = '$base$counter';
        counter++;
      }
    }

    return username;
  }

  Future<void> updateOnlineStatus(bool isOnline) async {
    final user = currentUser;
    if (user == null) return;
    try {
      await _firestore.collection(FirestoreCollections.users).doc(user.uid).set({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> updateFcmToken(String? token) async {
    final user = currentUser;
    if (user == null) return;
    try {
      await _firestore.collection(FirestoreCollections.users).doc(user.uid).set({
        'fcmToken': token,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> signOut() async {
    try {
      await updateOnlineStatus(false);
      await _googleSignIn.signOut();
      await _auth.signOut();
    } catch (e) {
      await _auth.signOut();
    }
  }
}
