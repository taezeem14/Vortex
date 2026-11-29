import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../feed/models/post_model.dart';
import '../../../feed/presentation/widgets/post_card.dart';
import '../../../feed/providers/feed_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../../music/services/catalog_service.dart';
import '../../../profile/models/user_model.dart';
import '../../../profile/providers/user_providers.dart';

/// Authentic Instagram Explore & Search Screen:
/// Rounded Search pill, Staggered Instagram Mosaic Grid (alternating 2-row tall featured tiles!),
/// and live Search across Accounts, Audio (Sine Engine!), Posts, and Tags!
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late TabController _tabController;
  Timer? _debounceTimer;

  String _searchQuery = '';
  int _searchSeq = 0;
  List<UserModel> _usersResult = [];
  List<PostModel> _postsResult = [];
  List<Song> _audioResult = [];
  bool _isSearching = false;

  Box? _recentSearchesBox;
  List<String> _recentSearches = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    if (Hive.isBoxOpen('recent_searches')) {
      _recentSearchesBox = Hive.box('recent_searches');
      _loadRecentSearches();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    _tabController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _loadRecentSearches() {
    final list = _recentSearchesBox?.get('queries', defaultValue: <dynamic>[]) ?? <dynamic>[];
    setState(() => _recentSearches = List<String>.from(list));
  }

  void _saveSearchQuery(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final updated = List<String>.from(_recentSearches);
    updated.remove(trimmed);
    updated.insert(0, trimmed);
    if (updated.length > 10) updated.removeLast();
    _recentSearchesBox?.put('queries', updated);
    setState(() => _recentSearches = updated);
  }

  void _onSearchChanged(String query) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    setState(() {
      _searchQuery = query;
      if (query.trim().isEmpty) {
        _searchSeq++;
        _usersResult = [];
        _postsResult = [];
        _audioResult = [];
        _isSearching = false;
      }
    });
    if (query.trim().isEmpty) return;
    setState(() => _isSearching = true);
    _debounceTimer = Timer(const Duration(milliseconds: 450), _performSearch);
  }

  Future<void> _performSearch() async {
    final q = _searchQuery.trim();
    if (q.isEmpty) return;
    final seq = ++_searchSeq;
    setState(() => _isSearching = true);
    try {
      final currentUid = ref.read(authStateProvider).value?.uid ?? '';
      final results = await Future.wait<dynamic>([
        ref.read(userRepositoryProvider).searchUsers(q).catchError((_) => <UserModel>[]),
        ref.read(postRepositoryProvider).searchPosts(q).catchError((_) => <PostModel>[]),
        CatalogService.searchOnline(q, limit: 15).catchError((_) => <Song>[]),
      ]);
      if (mounted && seq == _searchSeq && _searchQuery.trim() == q) {
        setState(() {
          _usersResult = (results[0] as List<UserModel>).where((u) => u.uid != currentUid).toList();
          _postsResult = results[1] as List<PostModel>;
          _audioResult = results[2] as List<Song>;
          _isSearching = false;
        });
      }
    } catch (e) {
      debugPrint('Search error: $e');
      if (mounted && seq == _searchSeq) setState(() => _isSearching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feedPostsAsync = ref.watch(feedPostsProvider);

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 52,
        titleSpacing: 12,
        title: Container(
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.elevatedSurface,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: TextField(
            controller: _searchController,
            focusNode: _focusNode,
            onChanged: _onSearchChanged,
            onSubmitted: (val) {
              _debounceTimer?.cancel();
              if (val.trim().isNotEmpty) {
                _saveSearchQuery(val);
                _performSearch();
              }
            },
            style: AppTextStyles.smRegular.copyWith(fontSize: 14),
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search',
              hintStyle: AppTextStyles.smMuted.copyWith(fontSize: 14),
              prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), color: AppColors.mutedText, size: 18),
              prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 36),
              suffixIcon: _searchController.text.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                      child: Icon(Icons.cancel, color: AppColors.mutedText, size: 16),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 36),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ),
      body: _searchQuery.isEmpty
          ? _buildExploreMosaic(feedPostsAsync)
          : _buildSearchResults(),
    );
  }

  /// Authentic Instagram 3-column staggered mosaic: chunks of 5 posts where 1 tile spans 2 rows!
  Widget _buildExploreMosaic(AsyncValue<List<PostModel>> feedPostsAsync) {
    return feedPostsAsync.when(
      data: (posts) {
        if (posts.isEmpty) {
          return Center(child: Text('Nothing to explore yet', style: AppTextStyles.smMuted));
        }

        final blocks = <List<PostModel>>[];
        for (int i = 0; i < posts.length; i += 5) {
          blocks.add(posts.sublist(i, (i + 5 > posts.length) ? posts.length : i + 5));
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth > 0
                ? constraints.maxWidth
                : MediaQuery.of(context).size.width;
            final tileHeight = (availableWidth - 3) / 3;
            final blockHeight = tileHeight * 2 + 1.5;

            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(feedPostsProvider),
              color: AppColors.primaryText,
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 2, bottom: 20),
                itemCount: blocks.length,
                itemBuilder: (context, blockIndex) {
                  final chunk = blocks[blockIndex];
                  if (chunk.length < 5) {
                    return GridView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 1.5,
                        mainAxisSpacing: 1.5,
                      ),
                      itemCount: chunk.length,
                      itemBuilder: (_, idx) => _mosaicTile(chunk[idx]),
                    );
                  }

                  final tallOnRight = blockIndex % 2 == 0;

                  final smallGrid = Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: _mosaicTile(chunk[0])),
                              const SizedBox(width: 1.5),
                              Expanded(child: _mosaicTile(chunk[1])),
                            ],
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: _mosaicTile(chunk[2])),
                              const SizedBox(width: 1.5),
                              Expanded(child: _mosaicTile(chunk[3])),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );

                  final tallTile = Expanded(
                    flex: 1,
                    child: _mosaicTile(chunk[4]),
                  );

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 1.5),
                    child: SizedBox(
                      height: blockHeight,
                      child: Row(
                        children: tallOnRight
                            ? [smallGrid, const SizedBox(width: 1.5), tallTile]
                            : [tallTile, const SizedBox(width: 1.5), smallGrid],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
      loading: () => Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText)),
      error: (err, _) => AppErrorWidget(
        message: err.toString(),
        onRetry: () => ref.refresh(feedPostsProvider),
      ),
    );
  }

  Widget _mosaicTile(PostModel post) {
    final hasMedia = post.mediaURLs.isNotEmpty;
    return GestureDetector(
      onTap: () => _showPostDetail(post),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: AppColors.secondaryBackground,
            child: hasMedia
                ? ImageUtils.buildUniversalImage(
                    post.mediaURLs.first,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(color: AppColors.secondaryBackground),
                    errorWidget: (_, _, _) => Center(
                      child: Icon(Icons.broken_image_outlined, color: AppColors.mutedText),
                    ),
                  )
                : Center(child: Icon(Icons.article_outlined, color: AppColors.mutedText)),
          ),
          if (post.mediaURLs.length > 1)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.collections_rounded, color: Colors.white, size: 16),
            )
          else if (post.hasMusic)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.music_note_rounded, color: Colors.white, size: 16),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_isSearching) {
      return Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText));
    }

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryText,
          indicatorWeight: 1.5,
          labelColor: AppColors.primaryText,
          unselectedLabelColor: AppColors.mutedText,
          labelStyle: AppTextStyles.smBold,
          tabs: const [
            Tab(text: 'Accounts'),
            Tab(text: 'Audio'),
            Tab(text: 'Posts'),
            Tab(text: 'Tags'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildPeopleResults(),
              _buildAudioResults(),
              _buildPostsResults(false),
              _buildPostsResults(true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPeopleResults() {
    if (_usersResult.isEmpty) {
      return Center(child: Text('No accounts found', style: AppTextStyles.smMuted));
    }
    return ListView.builder(
      itemCount: _usersResult.length,
      itemBuilder: (context, index) {
        final user = _usersResult[index];
        return ListTile(
          leading: AppAvatar(imageUrl: user.photoURL, radius: 22),
          title: Row(
            children: [
              Flexible(
                child: Text(user.username, style: AppTextStyles.smBold, overflow: TextOverflow.ellipsis),
              ),
              VerifiedBadge(
                isVerified: user.isVerified,
                username: user.username,
                isAdminUser: user.isAdmin,
                size: 14,
              ),
            ],
          ),
          subtitle: Text(user.displayName, style: AppTextStyles.xsRegular),
          onTap: () {
            _saveSearchQuery(_searchQuery);
            context.push('/profile/${user.uid}');
          },
        );
      },
    );
  }

  Widget _buildAudioResults() {
    if (_audioResult.isEmpty) {
      return Center(child: Text('No audio found', style: AppTextStyles.smMuted));
    }
    return ListView.builder(
      itemCount: _audioResult.length,
      itemBuilder: (context, index) {
        final song = _audioResult[index];
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: song.artworkUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: song.artworkUrl,
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Container(
                      width: 46,
                      height: 46,
                      color: AppColors.elevatedSurface,
                      child: Icon(Icons.music_note, color: AppColors.mutedText),
                    ),
                  )
                : Container(
                    width: 46,
                    height: 46,
                    color: AppColors.elevatedSurface,
                    child: Icon(Icons.music_note, color: AppColors.mutedText),
                  ),
          ),
          title: Text(song.title, style: AppTextStyles.smBold, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(song.artist, style: AppTextStyles.xsRegular, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Icon(PhosphorIcons.playCircle(), color: AppColors.primaryText, size: 24),
          onTap: () {
            _saveSearchQuery(_searchQuery);
            AudioLyricsSheet.show(context, song: song);
          },
        );
      },
    );
  }

  Widget _buildPostsResults(bool hashtagsOnly) {
    final normalizedTag = _searchQuery.trim().replaceFirst('#', '').toLowerCase();
    final filtered = hashtagsOnly
        ? _postsResult
            .where((p) => p.tags.any((t) => t.toLowerCase().contains(normalizedTag)))
            .toList()
        : _postsResult;

    if (filtered.isEmpty) {
      return Center(child: Text('No posts found', style: AppTextStyles.smMuted));
    }

    return GridView.builder(
      padding: const EdgeInsets.only(top: 2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 1.5,
        mainAxisSpacing: 1.5,
      ),
      itemCount: filtered.length,
      itemBuilder: (_, idx) => _mosaicTile(filtered[idx]),
    );
  }

  void _showPostDetail(PostModel post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.primaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.96,
        minChildSize: 0.5,
        expand: false,
        builder: (_, ctrl) => SingleChildScrollView(
          controller: ctrl,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              PostCard(key: ValueKey(post.postId), post: post),
            ],
          ),
        ),
      ),
    );
  }
}
