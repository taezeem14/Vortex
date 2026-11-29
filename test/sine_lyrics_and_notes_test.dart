import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_clone/core/services/meme_bot_service.dart';
import 'package:whatsapp_clone/features/feed/models/post_model.dart';
import 'package:whatsapp_clone/features/music/services/lyrics_service.dart';
import 'package:whatsapp_clone/features/music/services/youtube_music_service.dart';
import 'package:whatsapp_clone/features/notes/models/note_model.dart';
import 'package:whatsapp_clone/features/profile/models/user_model.dart';

void main() {
  group('Sine Lyrics Engine', () {
    test('parses standard LRC timestamps and finds active line index', () {
      const lrc = '[00:05.50]First line here\n[00:10.00]Second line here\n[00:15.25]Third line here';
      final lines = LyricsService.parseLrc(lrc);
      expect(lines.length, 3);
      expect(lines[0].text, 'First line here');
      expect(lines[1].timestamp, const Duration(seconds: 10));
      expect(LyricsService.activeLineIndex(lines, const Duration(seconds: 12)), 1);
    });

    test('parses word-synced karaoke LRC tokens', () {
      const lrc = '[00:01.00]<00:01.00>Hello <00:01.50>world';
      final lines = LyricsService.parseLrc(lrc);
      expect(lines.length, 1);
      expect(lines.first.isWordSynced, isTrue);
      expect(lines.first.words.length, 2);
      expect(lines.first.text, 'Hello world');
    });

    test('cleans noisy YouTube video titles and extracts artist/title', () {
      final meta = YouTubeMusicService.parseYouTubeMetadata(
        'The Weeknd - Blinding Lights (Official Music Video) [4K]',
        'The Weeknd - Topic',
      );
      expect(meta.cleanTitle, 'Blinding Lights');
      expect(meta.cleanArtist, 'The Weeknd');
    });
  });

  group('Instagram Notes & Profile Music Models', () {
    test('NoteModel serializes and converts to Song cleanly', () {
      final now = DateTime.now();
      final note = NoteModel(
        noteId: 'u1',
        authorId: 'u1',
        text: 'Late night drive',
        songId: 'yt_4NRXx6U8ABQ',
        songTitle: 'Blinding Lights',
        songArtist: 'The Weeknd',
        clipStartMs: 45000,
        createdAt: now,
        expiresAt: now.add(const Duration(hours: 24)),
      );
      final parsed = NoteModel.fromJson(note.toJson());
      expect(parsed.hasMusic, isTrue);
      expect(parsed.clipStartMs, 45000);
      expect(parsed.toSong()?.title, 'Blinding Lights');
    });

    test('UserModel preserves profile song metadata', () {
      final user = UserModel(
        uid: 'u1',
        displayName: 'Taezeem',
        email: 'test@example.com',
        photoURL: '',
        username: 'taezeem',
        profileSongId: 'yt_abc12345678',
        profileSongTitle: 'Starboy',
        profileSongArtist: 'The Weeknd',
        profileSongClipStartMs: 12000,
      );
      final roundTrip = UserModel.fromJson(user.toJson());
      expect(roundTrip.hasProfileSong, isTrue);
      expect(roundTrip.toProfileSong()?.title, 'Starboy');
      expect(roundTrip.profileSongClipStartMs, 12000);
    });

    test('Existing/legacy users with a username are not prompted for username setup', () {
      // Old user doc where hasSetupUsername was missing or overwritten as false
      final existingUser = UserModel.fromJson({
        'uid': 'legacy_1',
        'displayName': 'Taezeem',
        'email': 'taezeem@example.com',
        'photoURL': '',
        'username': 'taezeem',
        'hasSetupUsername': false,
      });
      expect(existingUser.hasSetupUsername, isTrue);

      // Brand-new signup with empty username before ChooseUsernameScreen completes
      final brandNewUser = UserModel.fromJson({
        'uid': 'new_1',
        'displayName': 'New User',
        'email': 'new@example.com',
        'photoURL': '',
        'username': '',
        'hasSetupUsername': false,
      });
      expect(brandNewUser.hasSetupUsername, isFalse);
    });
  });

  group('MemeBot Strict SFW Content Filter', () {
    test('excludes dankmemes and adult/18+ subreddits from cleanSubreddits', () {
      expect(MemeBotService.cleanSubreddits.contains('dankmemes'), isFalse);
      expect(MemeBotService.cleanSubreddits.contains('animemes'), isFalse);
      expect(MemeBotService.cleanSubreddits.contains('goodanimemes'), isFalse);
      expect(MemeBotService.cleanSubreddits.contains('wholesomememes'), isTrue);
    });

    test('blocks 18+/NSFW/dankmemes posts while allowing clean wholesome memes', () {
      expect(MemeBotService.isSafeContent('When your code compiles on the first try'), isTrue);
      expect(MemeBotService.isSafeContent('18+ nsfw meme'), isFalse);
      expect(MemeBotService.isSafeContent('dankmemes highlight'), isFalse);

      final legacyDankPost = PostModel(
        postId: 'p1',
        authorId: 'memebot',
        caption: 'Random post #dankmemes',
        mediaURLs: const ['https://i.redd.it/example.jpg'],
        mediaType: 'image',
        likes: const [],
        likesCount: 0,
        commentsCount: 0,
        tags: const ['memes', 'dankmemes'],
        createdAt: DateTime.now(),
      );
      expect(MemeBotService.shouldHidePost(legacyDankPost), isTrue);

      final wholesomePost = PostModel(
        postId: 'p2',
        authorId: 'memebot',
        caption: 'Golden retriever helping carry groceries #memes #wholesome #wholesomememes',
        mediaURLs: const ['https://i.redd.it/puppy.jpg'],
        mediaType: 'image',
        likes: const [],
        likesCount: 0,
        commentsCount: 0,
        tags: const ['memes', 'wholesome', 'wholesomememes'],
        createdAt: DateTime.now(),
      );
      expect(MemeBotService.shouldHidePost(wholesomePost), isFalse);
    });
  });
}
