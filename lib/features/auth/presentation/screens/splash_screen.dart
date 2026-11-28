import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  void _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    context.go('/feed');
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
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  gradient: AppColors.instagramStoryGradient,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(
                  PhosphorIcons.camera(PhosphorIconsStyle.fill),
                  color: Colors.white,
                  size: 44,
                ),
              )
                  .animate()
                  .fadeIn(duration: 400.ms)
                  .scale(begin: const Offset(0.85, 0.85), duration: 400.ms, curve: Curves.easeOutBack),
            ),
            const Spacer(),
            Text('from', style: AppTextStyles.xsRegular),
            const SizedBox(height: 2),
            ShaderMask(
              shaderCallback: (bounds) => AppColors.instagramStoryGradient.createShader(bounds),
              child: Text(
                'Vortex',
                style: AppTextStyles.wordmark.copyWith(fontSize: 30, color: Colors.white),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}
