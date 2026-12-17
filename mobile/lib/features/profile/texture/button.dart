import 'package:flutter/material.dart';

class GisamButton extends StatelessWidget {
  const GisamButton({
    super.key,
    required this.content,
    this.onPressed,
    this.icon,
    this.iconEnd,
    this.variant = 'primary',
    this.size = 'medium',
    this.fullWidth = false,
    this.loading = false,
    this.disabled = false,
  });

  final String content;
  final VoidCallback? onPressed;
  final Widget? icon;
  final Widget? iconEnd;
  final String variant;
  final String size;
  final bool fullWidth;
  final bool loading;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isGhost = variant == 'ghost';
    final isOutline = variant == 'outline';
    final isSecondary = variant == 'secondary';
    final isDestructive = variant == 'destructive';

    final background = isGhost || isOutline
        ? Colors.transparent
        : isSecondary
            ? colors.secondary
            : isDestructive
                ? colors.error
                : colors.primary;

    final foreground = isGhost
        ? colors.primary
        : isOutline
            ? colors.onSurface
            : isSecondary
                ? colors.onSecondary
                : isDestructive
                    ? colors.onError
                    : colors.onPrimary;

    final horizontal = size == 'small'
        ? 16.0
        : size == 'large'
            ? 32.0
            : 24.0;

    final vertical = size == 'small'
        ? 8.0
        : size == 'large'
            ? 16.0
            : 12.0;

    final radius = size == 'small'
        ? 12.0
        : size == 'large'
            ? 28.0
            : 20.0;

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: Opacity(
        opacity: disabled ? 0.55 : 1,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: disabled || loading ? null : onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal,
                vertical: vertical,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: isOutline ? Border.all(color: colors.outline) : null,
              ),
              child: Center(
                child: loading
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icon != null) icon!,
                          if (icon != null) const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              content,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (iconEnd != null) const SizedBox(width: 8),
                          if (iconEnd != null) iconEnd!,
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
