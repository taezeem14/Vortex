import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/app.dart';
import 'core/services/meme_bot_service.dart';
import 'features/music/services/youtube_cipher_service.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    Future.microtask(() {
      MemeBotService.checkAndUploadDailyMeme();
      YouTubeCipherService.initialize();
    });
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }

  try {
    await Supabase.initialize(
      url: 'https://vrygxlpsqeoymlitvxbg.supabase.co',
      publishableKey: 'sb_publishable_TSpsaIAuyMXOrlPNrGk6Ow_OEv8FK6W',
    );
  } catch (e) {
    debugPrint('Supabase initialization failed: $e');
  }

  try {
    await Hive.initFlutter();
    await Hive.openBox('settings');
    await Hive.openBox('recent_searches');
    await Hive.openBox('feedCache');
  } catch (e) {
    debugPrint('Hive initialization failed: $e');
  }

  runApp(
    const ProviderScope(
      child: AntigravityApp(),
    ),
  );
}
