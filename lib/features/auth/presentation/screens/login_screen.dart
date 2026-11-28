import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../providers/auth_providers.dart';
import '../widgets/google_sign_in_button.dart';

/// Authentic Instagram Login & Sign Up Screen.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _isLoading = false;
  bool _isSignUp = false;

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  int _failedAttempts = 0;
  DateTime? _lockoutTime;
  DateTime? _lastSubmitTime;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    final now = DateTime.now();
    if (_lockoutTime != null && now.isBefore(_lockoutTime!)) {
      final remaining = _lockoutTime!.difference(now).inSeconds;
      context.showSnackBar('Too many attempts. Try again in $remaining seconds.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final credential = await ref.read(authRepositoryProvider).signInWithGoogle();
      if (credential != null && mounted) {
        context.go('/feed');
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Google Sign-In failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleEmailAuth() async {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    if (_lastSubmitTime != null && now.difference(_lastSubmitTime!).inSeconds < 2) return;
    _lastSubmitTime = now;

    if (_lockoutTime != null && now.isBefore(_lockoutTime!)) {
      final remaining = _lockoutTime!.difference(now).inSeconds;
      context.showSnackBar('Too many attempts. Try again in $remaining seconds.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      if (_isSignUp) {
        await repo.signUpWithEmailPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim(),
        );
      } else {
        await repo.signInWithEmailPassword(
          _emailController.text.trim(),
          _passwordController.text,
        );
      }
      _failedAttempts = 0;
      _lockoutTime = null;
      if (mounted) context.go('/feed');
    } catch (e) {
      _failedAttempts++;
      if (_failedAttempts >= 3) {
        _lockoutTime = DateTime.now().add(const Duration(seconds: 30));
      }
      if (mounted) context.showSnackBar('Authentication failed: $e', isError: true);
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
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF5851DB).withValues(alpha: 0.38),
                            blurRadius: 26,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/icon/vortex_icon.png',
                          width: 78,
                          height: 78,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [
                          Color(0xFF3B82F6),
                          Color(0xFF5851DB),
                          Color(0xFF833AB4),
                          Color(0xFFC13584),
                        ],
                        begin: Alignment.bottomLeft,
                        end: Alignment.topRight,
                      ).createShader(bounds),
                      child: Text(
                        'Vortex',
                        style: AppTextStyles.wordmark.copyWith(
                          fontSize: 48,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          if (_isSignUp) ...[
                            TextFormField(
                              controller: _nameController,
                              style: AppTextStyles.smRegular,
                              decoration: const InputDecoration(hintText: 'Full Name'),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name' : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            style: AppTextStyles.smRegular,
                            decoration: const InputDecoration(hintText: 'Email address'),
                            validator: Validators.validateEmail,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: true,
                            style: AppTextStyles.smRegular,
                            decoration: const InputDecoration(hintText: 'Password'),
                            validator: Validators.validatePassword,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleEmailAuth,
                              child: Text(_isSignUp ? 'Sign up' : 'Log in'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(child: Divider(color: AppColors.borderDivider)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text('OR', style: AppTextStyles.xsBold.copyWith(color: AppColors.mutedText)),
                        ),
                        Expanded(child: Divider(color: AppColors.borderDivider)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    GoogleSignInButton(
                      isLoading: _isLoading,
                      onPressed: _handleGoogleSignIn,
                    ),
                    const SizedBox(height: 36),
                    Divider(color: AppColors.borderDivider),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _isSignUp ? 'Have an account? ' : "Don't have an account? ",
                          style: AppTextStyles.smMuted,
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _isSignUp = !_isSignUp),
                          child: Text(
                            _isSignUp ? 'Log in.' : 'Sign up.',
                            style: AppTextStyles.smBold.copyWith(color: AppColors.instagramBlue),
                          ),
                        ),
                      ],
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
