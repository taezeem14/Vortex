import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCYKGTSqYxcxUVKPM10Zc5e0KOHQRdFdqs',
    appId: '1:691226315511:web:179201415bf0cf772121f2',
    messagingSenderId: '691226315511',
    projectId: 'taezeems-whatsapp',
    authDomain: 'taezeems-whatsapp.firebaseapp.com',
    storageBucket: 'taezeems-whatsapp.firebasestorage.app',
    measurementId: 'G-P8PTCGS5W8',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDg_D7KHOh3pkc6CNTh5gbDUpixtsw67vA',
    appId: '1:691226315511:android:040b2c694233c4792121f2',
    messagingSenderId: '691226315511',
    projectId: 'taezeems-whatsapp',
    storageBucket: 'taezeems-whatsapp.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'placeholder-api-key',
    appId: '1:123456:ios:1234',
    messagingSenderId: '123456',
    projectId: 'placeholder-project-id',
    storageBucket: 'placeholder-project-id.appspot.com',
    iosBundleId: 'com.antigravity.messaging',
  );
}
