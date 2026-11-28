import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../providers/auth_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  static const LinearGradient _vortexInstagramGradient = LinearGradient(
    colors: [
      Color(0xFF3B82F6), // Electric Blue
      Color(0xFF5851DB), // Instagram Purplish-Blue Indigo
      Color(0xFF833AB4), // Instagram Royal Purple
      Color(0xFFC13584), // Instagram Violet-Magenta
    ],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  void _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    final authAsync = ref.read(authStateProvider);
    if (authAsync.isLoading) return; // GoRouter refreshListenable will redirect once auth resolves.
    context.go(authAsync.value != null ? '/feed' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Center(
              child: Container(
                width: 108,
                height: 108,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5851DB).withValues(alpha: 0.42),
                      blurRadius: 34,
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: const Color(0xFF833AB4).withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/icon/vortex_icon.png',
                    width: 108,
                    height: 108,
                    fit: BoxFit.cover,
                  ),
                ),
              )
                  .animate()
                  .fadeIn(duration: 420.ms)
                  .scale(
                    begin: const Offset(0.82, 0.82),
                    duration: 460.ms,
                    curve: Curves.easeOutBack,
                  ),
            ),
            const Spacer(),
            Text('from', style: AppTextStyles.xsRegular),
            const SizedBox(height: 2),
            ShaderMask(
              shaderCallback: (bounds) => _vortexInstagramGradient.createShader(bounds),
              child: Text(
                'Vortex',
                style: AppTextStyles.wordmark.copyWith(fontSize: 32, color: Colors.white),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}
