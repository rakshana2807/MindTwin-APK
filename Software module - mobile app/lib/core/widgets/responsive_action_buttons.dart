import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

enum ResponsiveButtonVariant {
  primary,
  outlined,
  emerald,
  destructive,
  text,
}

class ResponsiveActionButtonSpec {
  final Key? key;
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final ResponsiveButtonVariant variant;
  final double? minHeight;
  final Color? foregroundColor;

  const ResponsiveActionButtonSpec({
    this.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.variant = ResponsiveButtonVariant.primary,
    this.minHeight,
    this.foregroundColor,
  });

  bool get _isPrimaryLike =>
      variant == ResponsiveButtonVariant.primary ||
      variant == ResponsiveButtonVariant.emerald ||
      variant == ResponsiveButtonVariant.destructive;
}

/// Shared responsive action button container that prevents mid-word breaks
/// and cramped action rows across games, detail sheets, and dialogs.
///
/// Lays buttons out in a balanced, equal-height horizontal [Row] whenever every
/// label fits cleanly on one line at readable size; switches smoothly to a
/// two-row or stacked full-width [Column] on narrow mobile widths or scaled text.
class ResponsiveActionButtons extends StatelessWidget {
  final List<ResponsiveActionButtonSpec> actions;
  final double spacing;
  final double runSpacing;
  final double minHeight;
  final double fontSize;
  final bool stackPrimaryFirst;

  const ResponsiveActionButtons({
    super.key,
    required this.actions,
    this.spacing = 10,
    this.runSpacing = 10,
    this.minHeight = 46,
    this.fontSize = 13.5,
    this.stackPrimaryFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.hasBoundedWidth && constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 44;
        return buildForWidth(context, maxW);
      },
    );
  }

  /// Builds the layout for a known [availableWidth]. Useful inside
  /// intrinsic-width containers such as [AlertDialog] where [LayoutBuilder] is
  /// disallowed.
  Widget buildForWidth(BuildContext context, double availableWidth) {
    final textScaler = MediaQuery.textScalerOf(context);
    final baseStyle = DefaultTextStyle.of(context).style.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        );
    final textDirection = Directionality.of(context);

    final neededWidths = actions.map((spec) {
      final painter = TextPainter(
        text: TextSpan(text: spec.label, style: baseStyle),
        maxLines: 1,
        textScaler: textScaler,
        textDirection: textDirection,
      )..layout();
      final hPad = spec.variant == ResponsiveButtonVariant.text ? 12.0 : 14.0;
      final iconChrome = spec.icon != null ? 28.0 : 0.0;
      return painter.width + (hPad * 2) + iconChrome + 10.0;
    }).toList();

    Widget buildRow(List<int> indices) {
      final totalGap = spacing * (indices.length - 1);
      final usableW = (availableWidth - totalGap).clamp(0.0, double.infinity);
      final equalSlotW = usableW / indices.length;
      final equalFitsAll = indices.every((i) => neededWidths[i] <= equalSlotW);
      final sumNeeded =
          indices.fold<double>(0.0, (acc, i) => acc + neededWidths[i]);
      final slack = (usableW - sumNeeded).clamp(0.0, double.infinity);

      final rowChildren = <Widget>[];
      for (var pos = 0; pos < indices.length; pos++) {
        final idx = indices[pos];
        if (pos > 0) rowChildren.add(SizedBox(width: spacing));
        final int flex = equalFitsAll
            ? 1
            : (neededWidths[idx] + slack / indices.length)
                .round()
                .clamp(1, 10000);
        rowChildren.add(
          Expanded(
            flex: flex,
            child: _buildButton(
              context,
              actions[idx],
              enforceSingleLine: true,
            ),
          ),
        );
      }
      return Row(children: rowChildren);
    }

    final totalNeededAll =
        neededWidths.fold<double>(0.0, (a, b) => a + b) +
            spacing * (actions.length - 1);

    if (totalNeededAll <= availableWidth) {
      return buildRow(List<int>.generate(actions.length, (i) => i));
    }

    if (actions.length == 3 &&
        (neededWidths[0] + neededWidths[1] + spacing) <= availableWidth) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          buildRow([0, 1]),
          SizedBox(height: runSpacing),
          _buildButton(
            context,
            actions[2],
            enforceSingleLine: neededWidths[2] <= availableWidth,
            expandFullWidth: true,
          ),
        ],
      );
    }

    final ordered = List<int>.generate(actions.length, (i) => i);
    if (stackPrimaryFirst) {
      ordered.sort((a, b) {
        final pa = actions[a]._isPrimaryLike ? 0 : 1;
        final pb = actions[b]._isPrimaryLike ? 0 : 1;
        if (pa != pb) return pa.compareTo(pb);
        return a.compareTo(b);
      });
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < ordered.length; i++) ...[
          if (i > 0) SizedBox(height: runSpacing),
          _buildButton(
            context,
            actions[ordered[i]],
            enforceSingleLine: neededWidths[ordered[i]] <= availableWidth,
            expandFullWidth: true,
          ),
        ],
      ],
    );
  }

  Widget _buildButton(
    BuildContext context,
    ResponsiveActionButtonSpec spec, {
    required bool enforceSingleLine,
    bool expandFullWidth = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveHeight = spec.minHeight ?? minHeight;
    final hPad = spec.variant == ResponsiveButtonVariant.text ? 12.0 : 14.0;
    final labelStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      color: spec.foregroundColor,
    );

    final labelWidget = Text(
      spec.label,
      maxLines: enforceSingleLine ? 1 : 2,
      softWrap: !enforceSingleLine,
      textAlign: TextAlign.center,
      overflow:
          enforceSingleLine ? TextOverflow.visible : TextOverflow.ellipsis,
      style: labelStyle,
    );

    final minSize = expandFullWidth
        ? Size(double.infinity, effectiveHeight)
        : Size(0, effectiveHeight);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final padding = EdgeInsets.symmetric(horizontal: hPad, vertical: 10);

    switch (spec.variant) {
      case ResponsiveButtonVariant.primary:
      case ResponsiveButtonVariant.emerald:
      case ResponsiveButtonVariant.destructive:
        final bg = spec.variant == ResponsiveButtonVariant.emerald
            ? const Color(0xFF10B981)
            : (spec.variant == ResponsiveButtonVariant.destructive
                ? AppColors.errorRed
                : AppColors.primary);
        final style = ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: spec.foregroundColor ?? Colors.white,
          minimumSize: minSize,
          padding: padding,
          shape: shape,
          elevation: 0,
        );
        if (spec.icon != null) {
          return ElevatedButton.icon(
            key: spec.key,
            onPressed: spec.onPressed,
            style: style,
            icon: Icon(spec.icon, size: 17),
            label: labelWidget,
          );
        }
        return ElevatedButton(
          key: spec.key,
          onPressed: spec.onPressed,
          style: style,
          child: labelWidget,
        );

      case ResponsiveButtonVariant.outlined:
        final defaultFg = spec.foregroundColor ??
            (isDark ? AppColors.primaryLight : AppColors.primary);
        final borderColor = spec.foregroundColor != null
            ? spec.foregroundColor!.withValues(alpha: 0.45)
            : defaultFg.withValues(alpha: 0.38);
        final style = OutlinedButton.styleFrom(
          foregroundColor: defaultFg,
          side: BorderSide(color: borderColor),
          minimumSize: minSize,
          padding: padding,
          shape: shape,
        );
        if (spec.icon != null) {
          return OutlinedButton.icon(
            key: spec.key,
            onPressed: spec.onPressed,
            style: style,
            icon: Icon(spec.icon, size: 17, color: defaultFg),
            label: labelWidget,
          );
        }
        return OutlinedButton(
          key: spec.key,
          onPressed: spec.onPressed,
          style: style,
          child: labelWidget,
        );

      case ResponsiveButtonVariant.text:
        final defaultFg = spec.foregroundColor ??
            (isDark ? AppColors.darkTextSecondary : AppColors.primary);
        final style = TextButton.styleFrom(
          foregroundColor: defaultFg,
          minimumSize: minSize,
          padding: padding,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        );
        if (spec.icon != null) {
          return TextButton.icon(
            key: spec.key,
            onPressed: spec.onPressed,
            style: style,
            icon: Icon(spec.icon, size: 17),
            label: labelWidget,
          );
        }
        return TextButton(
          key: spec.key,
          onPressed: spec.onPressed,
          style: style,
          child: labelWidget,
        );
    }
  }
}

/// Safe responsive action bar for [AlertDialog] (`actions` slot) that avoids
/// [LayoutBuilder] inside [IntrinsicWidth] while still stacking or balancing
/// buttons cleanly on narrow screens and large text scales.
class ResponsiveDialogActions extends StatelessWidget {
  final List<ResponsiveActionButtonSpec> actions;

  const ResponsiveDialogActions({
    super.key,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    // Material AlertDialog leaves ~80dp horizontal inset + 48dp actionsPadding.
    final dialogInnerW = (screenW - 128.0).clamp(180.0, 420.0);
    return SizedBox(
      width: dialogInnerW,
      child: ResponsiveActionButtons(
        actions: actions,
        minHeight: 44,
        stackPrimaryFirst: true,
      ).buildForWidth(context, dialogInnerW),
    );
  }
}
