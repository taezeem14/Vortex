import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../models/song_model.dart';
import '../../services/audio_preview_manager.dart';
import '../../services/catalog_service.dart';
import 'synced_lyrics_view.dart';

/// Authentic Instagram Music Picker powered by Sine's YouTube/Piped/iTunes Catalog
/// + 30-second clip trimmer + live synchronized lyrics preview.
class MusicPickerSheet extends StatefulWidget {
  final SelectedMusicClip? initialSelection;

  const MusicPickerSheet({super.key, this.initialSelection});

  static Future<SelectedMusicClip?> show(
    BuildContext context, {
    SelectedMusicClip? initialSelection,
  }) async {
    final result = await showModalBottomSheet<SelectedMusicClip>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MusicPickerSheet(initialSelection: initialSelection),
    );
    await AudioPreviewManager.instance.stop();
    return result;
  }

  @override
  State<MusicPickerSheet> createState() => _MusicPickerSheetState();
}

class _MusicPickerSheetState extends State<MusicPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final AudioPreviewManager _audio = AudioPreviewManager.instance;
  Timer? _debounce;

  int _requestSeq = 0;
  String _selectedCategory = 'for_you';
  List<Song> _songs = [];
  bool _isLoading = true;
  Song? _trimmingSong;
  int _clipStartMs = 0;

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudioUpdate);
    if (widget.initialSelection != null) {
      _trimmingSong = widget.initialSelection!.song;
      _clipStartMs = widget.initialSelection!.clipStartMs;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _trimmingSong == null) return;
        _audio.playSong(
          _trimmingSong!,
          contextId: 'picker_${_trimmingSong!.id}',
          clipStartMs: _clipStartMs,
          clipDurationMs: 30000,
          loopClip: true,
          loadLyrics: true,
        );
      });
    }
    _loadCategory(_selectedCategory);
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioUpdate);
    _debounce?.cancel();
    _searchController.dispose();
    final active = _audio.activeContextId ?? '';
    if (active.startsWith('picker_') || active.startsWith('preview_')) {
      _audio.stop();
    }
    super.dispose();
  }

  void _onAudioUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _loadCategory(String key) async {
    final seq = ++_requestSeq;
    setState(() {
      _selectedCategory = key;
      _isLoading = true;
    });
    final list = await CatalogService.fetchCategory(key);
    if (mounted && seq == _requestSeq) {
      setState(() {
        _songs = list;
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _loadCategory(_selectedCategory);
      return;
    }
    final seq = ++_requestSeq;
    setState(() => _isLoading = true);
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final results = await CatalogService.searchOnline(trimmed);
      if (mounted && seq == _requestSeq) {
        setState(() {
          _songs = results;
          _isLoading = false;
        });
      }
    });
  }

  void _openClipTrimmer(Song song) {
    HapticFeedback.selectionClick();
    setState(() {
      _trimmingSong = song;
      _clipStartMs = 0;
    });
    _audio.playSong(
      song,
      contextId: 'picker_${song.id}',
      clipStartMs: 0,
      clipDurationMs: 30000,
      loopClip: true,
      loadLyrics: true,
    );
  }

  void _confirmSelection() {
    final song = _trimmingSong;
    if (song == null) return;
    String? snippet;
    if (_audio.currentSong?.id == song.id) {
      final lines = _audio.lyrics.syncedLyrics.where((l) => l.text.trim().isNotEmpty).toList();
      if (lines.isNotEmpty) {
        final startDur = Duration(milliseconds: _clipStartMs);
        final idx = lines.indexWhere((l) => l.timestamp >= startDur);
        final line = idx >= 0 ? lines[idx] : lines.last;
        snippet = line.text.trim();
      }
    }
    Navigator.pop(
      context,
      SelectedMusicClip(
        song: song,
        clipStartMs: _clipStartMs,
        clipDurationMs: 30000,
        lyricsSnippet: snippet,
      ),
    );
  }

  String _formatMs(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final dur = Duration(milliseconds: safeMs);
    final m = dur.inMinutes;
    final s = (dur.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.88,
        decoration: BoxDecoration(
          color: AppColors.secondaryBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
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
              const SizedBox(height: 10),
              if (_trimmingSong != null) _buildClipTrimmerView(_trimmingSong!) else _buildBrowseView(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrowseView() {
    return Expanded(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Text('Music', style: AppTextStyles.lgBold),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'SINE ENGINE',
                    style: AppTextStyles.xsBold.copyWith(
                      color: AppColors.primaryAccent,
                      fontSize: 9.5,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(PhosphorIcons.x(), color: AppColors.primaryText, size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          // Instagram Search Pill
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.elevatedSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: AppTextStyles.smRegular.copyWith(color: AppColors.primaryText, fontSize: 14),
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search music, artists, or lyrics...',
                  hintStyle: AppTextStyles.smMuted.copyWith(fontSize: 14),
                  prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18, color: AppColors.mutedText),
                  prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                          child: Icon(Icons.cancel, size: 16, color: AppColors.mutedText),
                        )
                      : null,
                  suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 38),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          // Category Chips
          if (_searchController.text.trim().isEmpty)
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: CatalogService.categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = CatalogService.categories[index];
                  final selected = cat.key == _selectedCategory;
                  return GestureDetector(
                    onTap: () => _loadCategory(cat.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primaryText : AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        cat.title,
                        style: AppTextStyles.xsBold.copyWith(
                          color: selected ? AppColors.primaryBackground : AppColors.primaryText,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 10),
          // Song List
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primaryAccent,
                    ),
                  )
                : _songs.isEmpty
                    ? Center(
                        child: Text('No tracks found', style: AppTextStyles.smMuted),
                      )
                    : ListView.builder(
                        itemCount: _songs.length,
                        itemBuilder: (context, index) {
                          final song = _songs[index];
                          final ctxId = 'preview_${song.id}';
                          final isPlaying = _audio.isPlayingContext(ctxId);
                          final isLoading = _audio.isLoadingContext(ctxId);

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            onTap: () => _openClipTrimmer(song),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: song.artworkUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: song.artworkUrl,
                                      width: 52,
                                      height: 52,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) => Container(
                                        width: 52,
                                        height: 52,
                                        color: AppColors.elevatedSurface,
                                        child: Icon(Icons.music_note, color: AppColors.mutedText),
                                      ),
                                    )
                                  : Container(
                                      width: 52,
                                      height: 52,
                                      color: AppColors.elevatedSurface,
                                      child: Icon(Icons.music_note, color: AppColors.mutedText),
                                    ),
                            ),
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.smBold.copyWith(fontSize: 14),
                            ),
                            subtitle: Text(
                              '${song.artist} • ${_formatMs(song.duration.inMilliseconds)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.xsRegular,
                            ),
                            trailing: GestureDetector(
                              onTap: () {
                                _audio.playSong(
                                  song,
                                  contextId: ctxId,
                                  clipStartMs: 0,
                                  clipDurationMs: 30000,
                                  loadLyrics: false,
                                );
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isPlaying ? AppColors.primaryAccent : AppColors.borderDivider,
                                    width: 1.5,
                                  ),
                                ),
                                child: isLoading
                                    ? Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primaryAccent,
                                        ),
                                      )
                                    : Icon(
                                        isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                        size: 20,
                                        color: isPlaying ? AppColors.primaryAccent : AppColors.primaryText,
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildClipTrimmerView(Song song) {
    final totalMs = song.duration.inMilliseconds > 0 ? song.duration.inMilliseconds : 180000;
    final maxStartMs = (totalMs - 30000).clamp(0, totalMs);
    final ctxId = 'picker_${song.id}';
    final isPlaying = _audio.isPlayingContext(ctxId);
    final isLoading = _audio.isLoadingContext(ctxId);

    return Expanded(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.primaryText),
                  onPressed: () {
                    _audio.stop();
                    setState(() => _trimmingSong = null);
                  },
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        song.title,
                        style: AppTextStyles.smBold,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        song.artist,
                        style: AppTextStyles.xsRegular,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _confirmSelection,
                  child: Text(
                    'Done',
                    style: AppTextStyles.baseBold.copyWith(color: AppColors.primaryAccent),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: AppColors.borderDivider, height: 1),
          // Live Synchronized Lyrics Preview powered by Sine
          Expanded(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF141414), Color(0xFF0A0A0A)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderDivider),
              ),
              child: SyncedLyricsView(song: song, compact: false),
            ),
          ),
          // 30-second Instagram Clip Scrubber
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            decoration: BoxDecoration(
              color: AppColors.primaryBackground,
              border: Border(top: BorderSide(color: AppColors.borderDivider, width: 0.5)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: song.artworkUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: song.artworkUrl,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                width: 44,
                                height: 44,
                                color: AppColors.elevatedSurface,
                                child: const Icon(Icons.music_note, color: Colors.white),
                              ),
                            )
                          : Container(
                              width: 44,
                              height: 44,
                              color: AppColors.elevatedSurface,
                              child: const Icon(Icons.music_note, color: Colors.white),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('30s Clip Selection', style: AppTextStyles.xsBold),
                          Text(
                            '${_formatMs(_clipStartMs)} – ${_formatMs((_clipStartMs + 30000).clamp(0, totalMs))}',
                            style: AppTextStyles.xsRegular,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        _audio.playSong(
                          song,
                          contextId: ctxId,
                          clipStartMs: _clipStartMs,
                          clipDurationMs: 30000,
                        );
                      },
                      icon: isLoading
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryAccent),
                            )
                          : Icon(
                              isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                              size: 38,
                              color: AppColors.primaryText,
                            ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.primaryAccent,
                    inactiveTrackColor: AppColors.borderDivider,
                    thumbColor: Colors.white,
                    trackHeight: 4,
                  ),
                  child: Slider(
                    value: _clipStartMs.toDouble().clamp(0, maxStartMs > 0 ? maxStartMs.toDouble() : 1),
                    min: 0,
                    max: maxStartMs > 0 ? maxStartMs.toDouble() : 1,
                    onChanged: maxStartMs > 0
                        ? (val) {
                            setState(() => _clipStartMs = val.round());
                          }
                        : null,
                    onChangeEnd: maxStartMs > 0
                        ? (val) {
                            if (_audio.activeContextId != ctxId) {
                              _audio.playSong(
                                song,
                                contextId: ctxId,
                                clipStartMs: val.round(),
                                clipDurationMs: 30000,
                              );
                            } else {
                              _audio.updateClipWindow(val.round(), clipDurationMs: 30000);
                            }
                          }
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
