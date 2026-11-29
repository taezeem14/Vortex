import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../providers/auth_providers.dart';

class ChooseUsernameScreen extends ConsumerStatefulWidget {
  const ChooseUsernameScreen({super.key});

  @override
  ConsumerState<ChooseUsernameScreen> createState() => _ChooseUsernameScreenState();
}

class _ChooseUsernameScreenState extends ConsumerState<ChooseUsernameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();

  bool _isLoading = false;
  bool _isChecking = false;
  bool _isUnique = false;
  String? _errorText;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final existing = ref.read(currentUserDocProvider).value?.username ?? '';
      if (existing.isNotEmpty && _usernameController.text.isEmpty) {
        _usernameController.text = existing;
        _onUsernameChanged(existing);
        return;
      }
      final authUser = ref.read(authStateProvider).value;
      if (authUser != null && _usernameController.text.isEmpty) {
        try {
          final suggested = await ref
              .read(authRepositoryProvider)
              .suggestAvailableUsername(
                authUser.displayName ?? '',
                authUser.email ?? '',
              );
          if (mounted && _usernameController.text.isEmpty && suggested.isNotEmpty) {
            _usernameController.text = suggested;
            _onUsernameChanged(suggested);
          }
        } catch (_) {}
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onUsernameChanged(String val) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    final cleanVal = val.trim().toLowerCase();
    if (cleanVal.isEmpty) {
      setState(() {
        _isUnique = false;
        _errorText = null;
        _isChecking = false;
      });
      return;
    }

    if (cleanVal.length < 3) {
      setState(() {
        _isUnique = false;
        _errorText = 'Must be at least 3 characters';
        _isChecking = false;
      });
      return;
    }

    if (cleanVal.length > 24) {
      setState(() {
        _isUnique = false;
        _errorText = 'Must be 24 characters or less';
        _isChecking = false;
      });
      return;
    }

    if (!RegExp(r'^[a-z0-9_.]+$').hasMatch(cleanVal)) {
      setState(() {
        _isUnique = false;
        _errorText = 'Only lowercase letters, numbers, dots, and underscores';
        _isChecking = false;
      });
      return;
    }

    setState(() {
      _isChecking = true;
      _errorText = null;
      _isUnique = false;
    });

    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final currentUid = ref.read(authStateProvider).value?.uid;
      try {
        final query = await FirebaseFirestore.instance
            .collection('users')
            .where('username', isEqualTo: cleanVal)
            .limit(2)
            .get();

        // Guard against stale async responses after the user kept typing.
        if (!mounted || _usernameController.text.trim().toLowerCase() != cleanVal) {
          return;
        }

        final isAvailable = query.docs.every((d) => d.id == currentUid);
        setState(() {
          _isChecking = false;
          _isUnique = isAvailable;
          _errorText = isAvailable ? null : 'Username is already taken';
        });
      } catch (e) {
        if (!mounted || _usernameController.text.trim().toLowerCase() != cleanVal) {
          return;
        }
        setState(() {
          _isChecking = false;
          _isUnique = false;
          _errorText = 'Error checking uniqueness';
        });
      }
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate() || !_isUnique || _isChecking) return;

    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    final username = _usernameController.text.trim().toLowerCase();
    if (username.length < 3 ||
        username.length > 24 ||
        !RegExp(r'^[a-z0-9_.]+$').hasMatch(username)) {
      setState(() {
        _isUnique = false;
        _errorText = 'Invalid username format';
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Re-verify uniqueness immediately before saving.
      final verify = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isEqualTo: username)
          .limit(2)
          .get();
      if (!verify.docs.every((d) => d.id == currentUser.uid)) {
        if (mounted) {
          setState(() {
            _isUnique = false;
            _errorText = 'Username was just taken. Try another.';
          });
        }
        return;
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .set({
        'username': username,
        'hasSetupUsername': true,
      }, SetOptions(merge: true));

      ref.invalidate(currentUserDocProvider);
      ref.read(usernameSetupCompletedProvider.notifier).setCompleted(true);

      if (mounted) {
        context.showSnackBar('Username configured! Welcome to Vortex.');
        context.go('/feed');
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Failed to update username: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.primaryBackground,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      PhosphorIcons.userCirclePlus(PhosphorIconsStyle.fill),
                      size: 72,
                      color: AppColors.primaryAccent,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Choose Your Handle',
                      style: AppTextStyles.xlBold,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Select a unique username to represent you on Vortex. Others can search and message you using this handle.',
                      style: AppTextStyles.smMuted,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    AppTextField(
                      controller: _usernameController,
                      labelText: 'Username',
                      hintText: 'username',
                      prefixIcon: Icon(PhosphorIcons.at(), size: 20),
                      onChanged: _onUsernameChanged,
                      errorText: _errorText,
                      suffixIcon: _isChecking
                          ? UnconstrainedBox(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent),
                                ),
                              ),
                            )
                          : (_isUnique
                              ? Icon(
                                  PhosphorIcons.checkCircle(PhosphorIconsStyle.fill),
                                  color: AppColors.primaryAccent,
                                )
                              : null),
                    ),
                    const SizedBox(height: 32),
                    AppButton(
                      text: 'Complete Setup',
                      onPressed: (_isUnique && !_isChecking) ? _handleSubmit : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
