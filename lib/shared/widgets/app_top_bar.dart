import 'package:flutter/material.dart';
import 'package:durvaeco/app/theme/tokens.dart';

/// Standardized Material 3 top application bar for Durva Eco Ware.
///
/// Enforces consistent single-line title typography, ellipsis overflow handling,
/// toolbar height, and accessible action touch targets across screens.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.centerTitle = false,
    this.bottom,
    this.backgroundColor = BrandColors.primary,
    this.foregroundColor = BrandColors.onPrimary,
    this.toolbarHeight,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final bool centerTitle;
  final PreferredSizeWidget? bottom;
  final Color backgroundColor;
  final Color foregroundColor;
  final double? toolbarHeight;

  double get _effectiveToolbarHeight =>
      toolbarHeight ?? (subtitle != null ? 64.0 : kToolbarHeight);

  @override
  Size get preferredSize => Size.fromHeight(
        _effectiveToolbarHeight + (bottom?.preferredSize.height ?? 0.0),
      );

  @override
  Widget build(BuildContext context) {
    final titleStyle = TextStyle(
      fontSize: FontSizes.subtitle,
      fontWeight: FontWeight.w600,
      color: foregroundColor,
      letterSpacing: -0.2,
      height: 1.2,
    );

    return AppBar(
      toolbarHeight: _effectiveToolbarHeight,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: centerTitle,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      titleSpacing: automaticallyImplyLeading || leading != null ? 4.0 : Spacing.md,
      iconTheme: IconThemeData(color: foregroundColor, size: 22),
      actionsIconTheme: IconThemeData(color: foregroundColor, size: 22),
      title: subtitle == null
          ? Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: titleStyle,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: centerTitle
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FontSizes.caption,
                    fontWeight: FontWeight.w400,
                    color: foregroundColor.withValues(alpha: 0.85),
                    height: 1.2,
                  ),
                ),
              ],
            ),
      actions: actions,
      bottom: bottom,
    );
  }
}

/// Clean, accessible icon action for [AppTopBar] with a 48x48 touch target.
class AppTopBarAddAction extends StatelessWidget {
  const AppTopBarAddAction({
    super.key,
    required this.onPressed,
    required this.tooltip,
    this.icon = Icons.add_circle_outline_rounded,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: Spacing.xs),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(
          icon,
          size: 24,
          color: BrandColors.onPrimary,
        ),
      ),
    );
  }
}
