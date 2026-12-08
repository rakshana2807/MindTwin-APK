import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../domain/garden_models.dart';

class GardenChallengesCard extends StatelessWidget {
  final List<GardenChallenge> challenges;
  final Function(String challengeId, int rewardXP) onClaim;

  const GardenChallengesCard({
    super.key,
    required this.challenges,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Sanctuary Intentions',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 14, color: Color(0xFF059669)),
                    const SizedBox(width: 4),
                    Text(
                      '${challenges.where((c) => c.completed).length}/${challenges.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: challenges.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final challenge = challenges[index];
              final isReadyToClaim =
                  !challenge.completed && challenge.currentCount >= challenge.targetCount;

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: challenge.completed
                      ? p.cardBottom.withValues(alpha: 0.65)
                      : p.cardBottom,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: challenge.completed
                        ? p.rimBorder
                        : AppColors.primary.withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: challenge.completed
                            ? const Color(0xFF10B981)
                            : isReadyToClaim
                                ? AppColors.primary
                                : p.rimBorder,
                      ),
                      child: Icon(
                        challenge.completed
                            ? Icons.check
                            : isReadyToClaim
                                ? Icons.card_giftcard_rounded
                                : Icons.radio_button_unchecked,
                        size: 16,
                        color: challenge.completed || isReadyToClaim
                            ? Colors.white
                            : p.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            challenge.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: challenge.completed
                                  ? p.textMuted
                                  : p.textPrimary,
                              decoration: challenge.completed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            challenge.description,
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isReadyToClaim)
                      ElevatedButton(
                        onPressed: () =>
                            onClaim(challenge.id, challenge.rewardXP),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          '+${challenge.rewardXP} XP',
                          style: const TextStyle(fontSize: 11),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${challenge.rewardXP} XP',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: p.isDark
                                ? AppColors.primaryLight
                                : AppColors.primaryDark,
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

