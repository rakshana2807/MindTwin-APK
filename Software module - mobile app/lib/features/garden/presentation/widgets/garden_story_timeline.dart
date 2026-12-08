import 'package:flutter/material.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../domain/garden_models.dart';

class GardenStoryTimeline extends StatelessWidget {
  final List<GardenStoryEvent> stories;

  const GardenStoryTimeline({super.key, required this.stories});

  @override
  Widget build(BuildContext context) {
    if (stories.isEmpty) return const SizedBox.shrink();
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return IcyNeumorphicCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_stories_rounded,
                  size: 18, color: p.accentBlue),
              const SizedBox(width: 8),
              Text(
                'Sanctuary Chronicles',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: stories.take(6).length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final story = stories[index];
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.cardBottom,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.rimBorder),
                ),
                child: Row(
                  children: [
                    Text(story.icon, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        story.text,
                        style: TextStyle(
                          fontSize: 12,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

