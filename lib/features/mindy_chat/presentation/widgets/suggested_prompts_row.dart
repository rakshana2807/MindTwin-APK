import 'package:flutter/material.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';

class SuggestedPromptsRow extends StatelessWidget {
  final ValueChanged<String> onSelectPrompt;
  final String language;

  const SuggestedPromptsRow({
    super.key,
    required this.onSelectPrompt,
    required this.language,
  });

  List<String> _getPrompts() {
    if (language.toLowerCase().contains('tamil') &&
        !language.toLowerCase().contains('tanglish')) {
      return [
        'நான் மனஅழுத்தமாக உணர்கிறேன்.',
        'என்னை ஆசுவாசப்படுத்த உதவுங்கள்.',
        'எனக்கு ஒரு மூச்சுப் பயிற்சி கொடுங்கள்.',
        'இந்த வாரம் எனது நல்வாழ்வு எவ்வாறு இருந்தது?',
        'நான் பேச விரும்புகிறேன்.',
      ];
    } else if (language.toLowerCase().contains('tanglish')) {
      return [
        'I am feeling stressed.',
        'Help me relax.',
        'Oru breathing exercise sollunga.',
        'How was my wellness this week?',
        'Enkooda konjam pesunga.',
      ];
    }
    return [
      'I am feeling stressed.',
      'Help me relax.',
      'How was my wellness this week?',
      'Give me a breathing exercise.',
      'I want to talk.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final prompts = _getPrompts();
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: prompts.map((prompt) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              label: Text(prompt),
              backgroundColor: p.cardTop,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.accentBlue,
              ),
              side: BorderSide(color: p.rimBorder, width: 1.1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onPressed: () => onSelectPrompt(prompt),
            ),
          );
        }).toList(),
      ),
    );
  }
}
