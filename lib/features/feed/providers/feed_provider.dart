import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'feed_state.dart';
import 'feed_notifier.dart';

final recommendedFeedStateProvider = NotifierProvider<FeedNotifier, FeedState>(() {
  return FeedNotifier();
});
