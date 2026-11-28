import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';

class MessageStatusIcon extends StatelessWidget {
  final String status;
  final double size;

  const MessageStatusIcon({
    super.key,
    required this.status,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'sending':
        return Icon(
          PhosphorIcons.clock(),
          size: size,
          color: AppColors.mutedText,
        );
      case 'sent':
        return Icon(
          PhosphorIcons.check(),
          size: size,
          color: AppColors.mutedText,
        );
      case 'delivered':
        return Icon(
          PhosphorIcons.checks(),
          size: size,
          color: AppColors.mutedText,
        );
      case 'read':
        return Icon(
          PhosphorIcons.checks(),
          size: size,
          color: Colors.blue,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
