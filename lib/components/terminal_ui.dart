import 'package:flutter/material.dart';
import '../theme/terminal_theme.dart';
import '../constants/app_constants.dart';

// Export the LogoWidget for easy access
export 'logo_widget.dart';

class TerminalButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final ButtonStyle? style;
  final Color? backgroundColor;
  final Color? textColor;
  final IconData? icon;
  final double? width;
  final double? height;

  const TerminalButton({
    super.key,
    required this.text,
    this.onPressed,
    this.style,
    this.backgroundColor,
    this.textColor,
    this.icon,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height ?? AppConstants.touchTargetMin,
      child: ElevatedButton(
        onPressed: onPressed,
        style: style ?? ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? TerminalColors.purple,
          foregroundColor: textColor ?? Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.defaultPadding,
            vertical: AppConstants.smallPadding,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          ),
          minimumSize: Size(width ?? double.infinity, height ?? AppConstants.touchTargetMin),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: AppConstants.smallPadding),
            ],
            Text(
              text,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                fontFamily: 'Courier New',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TerminalCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final bool showBorder;
  final Color? borderColor;

  const TerminalCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.showBorder = true,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding ?? const EdgeInsets.all(AppConstants.defaultPadding),
        decoration: BoxDecoration(
          border: showBorder
              ? Border.all(
                  color: borderColor ?? TerminalColors.purple.withOpacity(0.3),
                  width: 1,
                )
              : null,
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        ),
        child: child,
      ),
    );
  }
}

class TerminalTextField extends StatelessWidget {
  final String label;
  final String hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final int? maxLines;

  const TerminalTextField({
    super.key,
    required this.label,
    required this.hintText,
    this.controller,
    this.onChanged,
    this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: TerminalColors.purple,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppConstants.smallPadding),
        TextFormField(
          controller: controller,
          onChanged: onChanged,
          validator: validator,
          keyboardType: keyboardType,
          obscureText: obscureText,
          maxLines: maxLines,
          style: const TextStyle(color: TerminalColors.text),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Colors.grey),
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: TerminalColors.purple),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: TerminalColors.purple),
            ),
            errorBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.red),
            ),
            focusedErrorBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.red),
            ),
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}

class TerminalAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final VoidCallback? onLeadingPressed;

  const TerminalAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.onLeadingPressed,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: leading ??
          IconButton(
            icon: const Text(
              "<",
              style: TextStyle(
                fontSize: 24,
                color: TerminalColors.purple,
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: onLeadingPressed ?? () => Navigator.of(context).pop(),
          ),
      title: Text(
        title,
        style: const TextStyle(
          color: TerminalColors.purple,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      titleSpacing: 0,
      backgroundColor: TerminalColors.background,
      elevation: 0,
      iconTheme: const IconThemeData(color: TerminalColors.purple),
      actions: actions,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? loadingText;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.loadingText,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: Colors.black.withOpacity(0.7),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(
                    color: TerminalColors.purple,
                  ),
                  if (loadingText != null) ...[
                    const SizedBox(height: AppConstants.defaultPadding),
                    Text(
                      loadingText!,
                      style: const TextStyle(
                        color: TerminalColors.text,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class UnreadBadge extends StatelessWidget {
  final int count;
  final String? semanticLabel;
  final double? size;
  final Color? backgroundColor;
  final Color? textColor;
  final bool showBorder;

  const UnreadBadge({
    super.key,
    required this.count,
    this.semanticLabel,
    this.size,
    this.backgroundColor,
    this.textColor,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();

    final displayCount = count > 99 ? '99+' : count.toString();
    final badgeSize = size ?? 24.0;
    final bgColor = backgroundColor ?? TerminalColors.purple;
    final txtColor = textColor ?? Colors.white;

    return Semantics(
      label: semanticLabel ?? '$count unread messages',
      child: Container(
        constraints: BoxConstraints(
          minWidth: badgeSize,
          minHeight: badgeSize,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: count > 9 ? 6.0 : 4.0,
          vertical: 2.0,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(badgeSize / 2),
          border: showBorder ? Border.all(
            color: Colors.white.withOpacity(0.2),
            width: 1,
          ) : null,
          boxShadow: [
            BoxShadow(
              color: bgColor.withOpacity(0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          displayCount,
          style: TextStyle(
            color: txtColor,
            fontSize: badgeSize * 0.5,
            fontWeight: FontWeight.bold,
            fontFamily: 'Courier New',
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class TerminalSnackBar {
  static void show({
    required BuildContext context,
    required String message,
    String? actionLabel,
    VoidCallback? onActionPressed,
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: 'Courier New',
            color: Colors.white,
          ),
        ),
        backgroundColor: isError ? Colors.red : TerminalColors.purple,
        duration: AppConstants.snackBarDuration,
        action: actionLabel != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: TerminalColors.purple,
                onPressed: onActionPressed ?? () {},
              )
            : null,
      ),
    );
  }

  static void showSuccess(BuildContext context, String message) {
    show(context: context, message: message, isError: false);
  }

  static void showError(BuildContext context, String message) {
    show(context: context, message: message, isError: true);
  }

  static void showWithAction({
    required BuildContext context,
    required String message,
    required String actionLabel,
    required VoidCallback onActionPressed,
  }) {
    show(
      context: context,
      message: message,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
    );
  }
}
