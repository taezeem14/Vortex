import 'package:flutter/material.dart';

class StatusProgressBar extends StatelessWidget {
  final int count;
  final int currentIndex;
  final double progress;

  const StatusProgressBar({
    super.key,
    required this.count,
    required this.currentIndex,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
      child: Row(
        children: List.generate(count, (index) {
          double val = 0.0;
          if (index < currentIndex) {
            val = 1.0;
          } else if (index == currentIndex) {
            val = progress;
          }

          return Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 2.0),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(1.5),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: val,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
