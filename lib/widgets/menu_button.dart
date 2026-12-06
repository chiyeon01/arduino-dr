import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/widgets/pressable_3d.dart';
import 'package:flutter/material.dart';

/// 홈 화면과 센서 사용법 화면에서 쓰는 큰 메뉴 버튼.
class MenuButton extends StatelessWidget {
  final String label;
  final String description;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onPressed;

  const MenuButton({
    super.key,
    required this.label,
    required this.description,
    required this.icon,
    required this.isPrimary,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final foregroundColor = isPrimary ? Colors.white : mainColor;
    final borderRadius = BorderRadius.circular(20);

    return Pressable3D(
      onPressed: onPressed,
      borderRadius: borderRadius,
      depth: 3,
      depthColor: isPrimary
          ? Color.lerp(mainColor, Colors.black, 0.45)!
          : Color.lerp(mainColor, Colors.white, 0.72)!,
      shadowColor: mainColor.withValues(alpha: isPrimary ? 0.18 : 0.08),
      faceColor: isPrimary ? null : Colors.white,
      faceGradient: isPrimary
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                mainColor,
                Color.lerp(mainColor, Colors.black, 0.2)!,
              ],
            )
          : null,
      border: isPrimary
          ? null
          : Border.all(color: mainColor.withValues(alpha: 0.25)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPrimary
                    ? Colors.white.withValues(alpha: 0.18)
                    : mainColor.withValues(alpha: 0.08),
              ),
              child: Icon(icon, color: foregroundColor, size: 28),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: appText(
                      color: isPrimary ? Colors.white : Colors.black87,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    description,
                    style: appText(
                      color: isPrimary
                          ? Colors.white.withValues(alpha: 0.8)
                          : Colors.black54,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: foregroundColor,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
