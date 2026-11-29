import 'dart:async';
import 'dart:io' as io;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/supabase_storage_service.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/music_picker_sheet.dart';
import '../../models/user_model.dart';
import '../../providers/user_providers.dart';

/// Authentic Instagram Edit Profile Screen with Profile Photo, Name, Username, Pronouns,
/// Bio, Website, and Instagram Profile Music powered by Sine!
class EditProfileScreen extends ConsumerStatefulWidget {
  final UserModel user;

  const EditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _displayNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _pronounsController;
  late final TextEditingController _bioController;
  late final TextEditingController _websiteController;

  XFile? _newAvatarFile;
  SelectedMusicClip? _profileSong;
  bool _clearSong = false;
  final _picker = ImagePicker();

  bool _isLoading = false;
  bool _isCheckingUsername = false;
  String? _usernameError;
  Timer? _debounceTimer;
  int _usernameCheckSeq = 0;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController(text: widget.user.displayName);
    _usernameController = TextEditingController(text: widget.user.username);
    _pronounsController = TextEditingController(text: widget.user.pronouns ?? '');
    _bioController = TextEditingController(text: widget.user.bio);
    _websiteController = TextEditingController(text: widget.user.website ?? '');
    final existingSong = widget.user.toProfileSong();
    if (existingSong != null) {
      _profileSong = SelectedMusicClip(
        song: existingSong,
        clipStartMs: widget.user.profileSongClipStartMs,
      );
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _pronounsController.dispose();
    _bioController.dispose();
    _websiteController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    final seq = ++_usernameCheckSeq;
    final username = value.trim().toLowerCase();
    if (username.isEmpty) {
      setState(() {
        _isCheckingUsername = false;
        _usernameError = 'Username cannot be empty';
      });
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9_.]{3,24}$').hasMatch(username)) {
      setState(() {
        _isCheckingUsername = false;
        _usernameError = 'Use 3-24 letters, numbers, dots, or underscores';
      });
      return;
    }
    if (username == widget.user.username.toLowerCase()) {
      setState(() {
        _usernameError = null;
        _isCheckingUsername = false;
      });
      return;
    }
    setState(() {
      _isCheckingUsername = true;
      _usernameError = null;
    });
    _debounceTimer = Timer(const Duration(milliseconds: 450), () async {
      try {
        final unique = await ref.read(userRepositoryProvider).checkUsernameUnique(username, widget.user.uid);
        if (!mounted || seq != _usernameCheckSeq) return;
        setState(() {
          _usernameError = unique ? null : 'Username is already taken';
          _isCheckingUsername = false;
        });
      } catch (_) {
        if (!mounted || seq != _usernameCheckSeq) return;
        setState(() {
          _usernameError = 'Could not verify username. Check connection.';
          _isCheckingUsername = false;
        });
      }
    });
  }

  Future<void> _pickAvatar() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 600, maxHeight: 600);
    if (file != null && mounted) setState(() => _newAvatarFile = file);
  }

  Future<void> _pickProfileSong() async {
    final clip = await MusicPickerSheet.show(context, initialSelection: _profileSong);
    if (clip != null && mounted) {
      setState(() {
        _profileSong = clip;
        _clearSong = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() || _usernameError != null || _isCheckingUsername) return;
    final newUsername = _usernameController.text.trim().toLowerCase();
    if (!RegExp(r'^[a-zA-Z0-9_.]{3,24}$').hasMatch(newUsername)) {
      setState(() => _usernameError = 'Use 3-24 letters, numbers, dots, or underscores');
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (newUsername != widget.user.username.toLowerCase()) {
        final unique = await ref.read(userRepositoryProvider).checkUsernameUnique(newUsername, widget.user.uid);
        if (!unique) {
          if (mounted) {
            setState(() {
              _usernameError = 'Username is already taken';
              _isLoading = false;
            });
          }
          return;
        }
      }

      String avatarUrl = widget.user.photoURL;
      if (_newAvatarFile != null) {
        final ts = DateTime.now().millisecondsSinceEpoch;
        if (kIsWeb) {
          final bytes = await _newAvatarFile!.readAsBytes();
          avatarUrl = await SupabaseStorageService.uploadBytes(
            bytes,
            'avatars/${widget.user.uid}/avatar_$ts.jpg',
          );
        } else {
          final compressed = await ImageUtils.compressImage(io.File(_newAvatarFile!.path));
          avatarUrl = await SupabaseStorageService.uploadFile(
            compressed,
            'avatars/${widget.user.uid}/avatar_$ts.webp',
          );
        }
      }

      final fields = <String, dynamic>{
        'displayName': _displayNameController.text.trim(),
        'username': newUsername,
        'hasSetupUsername': true,
        'pronouns': _pronounsController.text.trim(),
        'bio': _bioController.text.trim(),
        'website': _websiteController.text.trim(),
        'photoURL': avatarUrl,
        'profileSongId': _clearSong ? null : _profileSong?.song.id,
        'profileSongTitle': _clearSong ? null : _profileSong?.song.title,
        'profileSongArtist': _clearSong ? null : _profileSong?.song.artist,
        'profileSongArtworkUrl': _clearSong ? null : _profileSong?.song.artworkUrl,
        'profileSongClipStartMs': _clearSong ? 0 : (_profileSong?.clipStartMs ?? 0),
      };

      await ref.read(userRepositoryProvider).updateProfileFields(widget.user.uid, fields);
      ref.invalidate(currentUserDocProvider);

      if (mounted) {
        context.showSnackBar('Profile updated');
        context.pop();
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Failed to save profile: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.primaryBackground,
        appBar: AppBar(
          backgroundColor: AppColors.primaryBackground,
          leading: IconButton(
            icon: Icon(PhosphorIcons.x(), color: AppColors.primaryText),
            onPressed: () => context.pop(),
          ),
          title: Text('Edit profile', style: AppTextStyles.mdBold),
          actions: [
            IconButton(
              icon: const Icon(Icons.check, color: AppColors.instagramBlue, size: 26),
              onPressed: _isLoading ? null : _saveProfile,
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            children: [
              // Avatar Editor
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _pickAvatar,
                      child: _newAvatarFile != null
                          ? ClipOval(
                              child: kIsWeb
                                  ? Image.network(_newAvatarFile!.path, width: 88, height: 88, fit: BoxFit.cover)
                                  : Image.file(io.File(_newAvatarFile!.path), width: 88, height: 88, fit: BoxFit.cover),
                            )
                          : AppAvatar(imageUrl: widget.user.photoURL, radius: 44),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: _pickAvatar,
                      child: Text(
                        'Edit picture',
                        style: AppTextStyles.smBold.copyWith(color: AppColors.instagramBlue),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              _igField('Name', _displayNameController, validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
              _igField('Username', _usernameController, onChanged: _onUsernameChanged, errorText: _usernameError),
              _igField('Pronouns', _pronounsController, hint: 'e.g. he/him, she/her'),
              _igField('Bio', _bioController, maxLines: 3),
              _igField('Link', _websiteController, hint: 'https://...'),

              const SizedBox(height: 10),
              Divider(color: AppColors.borderDivider, height: 1),
              // Instagram Profile Song Picker (Sine Powered)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                leading: (_profileSong != null && _profileSong!.song.artworkUrl.isNotEmpty)
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: CachedNetworkImage(
                          imageUrl: _profileSong!.song.artworkUrl,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText),
                        ),
                      )
                    : Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText),
                title: Text('Music', style: AppTextStyles.smRegular.copyWith(color: AppColors.mutedText)),
                subtitle: Text(
                  _profileSong != null
                      ? '${_profileSong!.song.title} · ${_profileSong!.song.artist}'
                      : 'Add a song to your profile',
                  style: AppTextStyles.smBold,
                ),
                trailing: _profileSong != null
                    ? IconButton(
                        icon: Icon(Icons.close, size: 18, color: AppColors.mutedText),
                        onPressed: () => setState(() {
                          _profileSong = null;
                          _clearSong = true;
                        }),
                      )
                    : Icon(PhosphorIcons.caretRight(), size: 18, color: AppColors.mutedText),
                onTap: _pickProfileSong,
              ),
              Divider(color: AppColors.borderDivider, height: 1),
            ],
          ),
        ),
      ),
    );
  }

  Widget _igField(
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
    String? errorText,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        onChanged: onChanged,
        validator: validator,
        style: AppTextStyles.baseRegular,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: errorText,
          filled: false,
          border: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.borderDivider)),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.borderDivider)),
          focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.instagramBlue)),
        ),
      ),
    );
  }
}
