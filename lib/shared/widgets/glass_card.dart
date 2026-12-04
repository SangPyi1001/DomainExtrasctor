import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// A reusable glassmorphism-style container.
///
/// Renders a rounded container with a subtle translucent surface, soft border,
/// and optional gradient. Used across the app for cards and panels.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.borderRadius = 22,
    this.onTap,
    this.showBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      padding: padding,
      margin: margin,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[
                  AppColors.glassHighlight,
                  Color(0x08000000),
                ]
              : const <Color>[
                  Color(0xFFFFFFFF),
                  Color(0xFFF4F6FB),
                ],
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(
                color: isDark
                    ? AppColors.glassBorder
                    : const Color(0x1A4A5070),
                width: 1,
              )
            : null,
        boxShadow: isDark
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0D1A1A2E),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );

    if (onTap == null) {
      return card;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(borderRadius),
      child: card,
    );
  }
}
