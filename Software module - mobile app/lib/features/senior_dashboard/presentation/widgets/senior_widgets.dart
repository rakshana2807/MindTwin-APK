import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';

class SeniorL10n {
  final String language;
  const SeniorL10n(this.language);

  bool get isTamil => language.toLowerCase() == 'tamil';
  bool get isTanglish => language.toLowerCase() == 'tanglish';

  String tr(String en, {String? ta, String? tanglish}) {
    if (isTamil && ta != null && ta.isNotEmpty) return ta;
    if (isTanglish && tanglish != null && tanglish.isNotEmpty) return tanglish;
    return en;
  }

  String get shortLangCode =>
      isTamil ? 'TA' : (isTanglish ? 'TG' : 'EN');

  String get riseAndShine => tr(
        'Rise & Shine,',
        ta: 'காலை வணக்கம்,',
        tanglish: 'Vanakkam,',
      );
  String get goodMorningTalk => tr(
        'Good Morning! Want to talk?',
        ta: 'வணக்கம்! பேசலாமா?',
        tanglish: 'Vanakkam! Pesalama?',
      );
  String get talkToMindy => tr(
        'Talk to Mindy',
        ta: 'Mindy உடன் பேசுங்கள்',
        tanglish: 'Talk to Mindy',
      );
  String get familySupport => tr(
        'My Support — Family Contacts',
        ta: 'என் குடும்பத் தொடர்புகள்',
        tanglish: 'En Family Contacts',
      );
}

class SeniorAppBar extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SeniorAppBar({
    super.key,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SeniorIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Back',
          onTap: () => context.pop(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SeniorTextStyles.heading(22),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class SeniorClayCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final Gradient? gradient;

  const SeniorClayCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 22,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (backgroundColor ?? SeniorColors.whiteCard) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? SeniorColors.border,
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: SeniorColors.primaryOrange.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      ),
    );
  }
}

class SeniorPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool outlined;

  const SeniorPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    if (outlined) {
      return SizedBox(
        height: 54,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: icon != null ? Icon(icon, size: 22) : const SizedBox.shrink(),
          label: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SeniorTextStyles.title(16, color: SeniorColors.deepOrange),
          ),
        ),
      );
    }
    return SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: icon != null ? Icon(icon, size: 22) : const SizedBox.shrink(),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SeniorTextStyles.title(16, color: Colors.white),
        ),
      ),
    );
  }
}

class SeniorIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? backgroundColor;
  final Color? iconColor;

  const SeniorIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.backgroundColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: backgroundColor ?? SeniorColors.whiteCard,
            border: Border.all(color: SeniorColors.border, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: SeniorColors.primaryOrange.withOpacity(0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 24,
            color: iconColor ?? SeniorColors.deepOrange,
          ),
        ),
      ),
    );
  }
}

class SeniorSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  const SeniorSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: SeniorTextStyles.title(18),
          ),
        ),
        if (actionLabel != null && onActionTap != null)
          TextButton(
            onPressed: onActionTap,
            child: Text(
              actionLabel!,
              style: SeniorTextStyles.label(14),
            ),
          ),
      ],
    );
  }
}

class SeniorLoadingState extends StatelessWidget {
  final String message;

  const SeniorLoadingState({super.key, this.message = 'Loading gently...'});

  @override
  Widget build(BuildContext context) {
    return SeniorClayCard(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: SeniorColors.primaryOrange),
          const SizedBox(height: 16),
          Text(message,
              textAlign: TextAlign.center, style: SeniorTextStyles.body(16)),
        ],
      ),
    );
  }
}

class SeniorEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SeniorEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return SeniorClayCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 46, color: SeniorColors.primaryOrange),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center, style: SeniorTextStyles.title(19)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center, style: SeniorTextStyles.body(15)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            SeniorPrimaryButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}
