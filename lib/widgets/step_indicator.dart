import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:flutter/material.dart';

/// 오류 판단의 단계 표시. (파일 첨부 → 촬영 → 결과)
class StepIndicator extends StatelessWidget {
  final int currentStep;

  const StepIndicator({super.key, required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final steps = ['파일 첨부', '촬영', '결과'];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(steps.length * 2 - 1, (index) {
        if (index.isOdd) {
          final isDone = index ~/ 2 < currentStep;

          return Expanded(
            child: Container(
              height: 2,
              margin: EdgeInsets.only(top: 15),
              color: isDone ? mainColor : mainColor.withValues(alpha: 0.15),
            ),
          );
        }

        final step = index ~/ 2;
        final isActive = step <= currentStep;

        return Column(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive ? mainColor : Colors.white,
                border: Border.all(
                  color: isActive
                      ? mainColor
                      : mainColor.withValues(alpha: 0.2),
                ),
              ),
              child: Text(
                '${step + 1}',
                style: appText(
                  color: isActive ? Colors.white : Colors.black38,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: 6),
            Text(
              steps[step],
              style: appText(
                fontSize: 12,
                color: isActive ? mainColor : Colors.black38,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        );
      }),
    );
  }
}
