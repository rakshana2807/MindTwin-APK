import 'package:flutter/material.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';

class LanguageSelectorSheet extends StatelessWidget {
  final String currentLanguage;
  final ValueChanged<String> onSelected;

  const LanguageSelectorSheet({
    super.key,
    required this.currentLanguage,
    required this.onSelected,
  });

  static const List<Map<String, String>> _langs = [
    {
      'code': 'English',
      'label': 'English',
      'sub': 'Standard natural English conversations',
    },
    {
      'code': 'Tamil',
      'label': 'Tamil (தமிழ்)',
      'sub': 'தூய தமிழ் உரையாடல் மற்றும் குரல் ஆதரவு',
    },
    {
      'code': 'Tanglish',
      'label': 'Tanglish',
      'sub': 'Tamil phrases written in English script',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.cardTop, p.cardBottom],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: p.rimBorder, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Mindy Conversation Language',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              IcyNeumorphicIconOrb(
                icon: Icons.close_rounded,
                size: 36,
                iconSize: 18,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._langs.map((l) {
            final isCurrent =
                currentLanguage.toLowerCase() == l['code']!.toLowerCase();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: isCurrent
                    ? p.accentBlue.withOpacity(p.isDark ? 0.18 : 0.10)
                    : p.inputFill,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isCurrent ? p.accentBlue : p.inputBorder,
                  width: isCurrent ? 1.6 : 1.0,
                ),
              ),
              child: ListTile(
                title: Text(
                  l['label']!,
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                    color: isCurrent ? p.accentBlue : p.textPrimary,
                  ),
                ),
                subtitle: Text(
                  l['sub']!,
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
                trailing: isCurrent
                    ? Icon(Icons.check_circle_rounded, color: p.accentBlue)
                    : null,
                onTap: () {
                  onSelected(l['code']!);
                  Navigator.pop(context);
                },
              ),
            );
          }),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}
