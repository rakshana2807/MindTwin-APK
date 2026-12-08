import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../digital_twin/presentation/widgets/twin_3d_viewer_widget.dart';
import '../../../digital_twin/presentation/widgets/twin_avatar_portrait.dart';
import '../../domain/gamification_models.dart';

class DigitalTwinAvatarCard extends StatefulWidget {
  final DigitalTwinVisualState visualState;
  final UserLevelInfo levelInfo;
  final int checkinsCount;
  final CharacterAppearancePreference characterPreference;
  final double? wellbeingScore;
  final Function(CharacterAppearancePreference)? onSelectCharacter;
  final VoidCallback? onOpenProfile;

  const DigitalTwinAvatarCard({
    super.key,
    required this.visualState,
    required this.levelInfo,
    required this.checkinsCount,
    required this.characterPreference,
    this.wellbeingScore,
    this.onSelectCharacter,
    this.onOpenProfile,
  });

  @override
  State<DigitalTwinAvatarCard> createState() => _DigitalTwinAvatarCardState();
}

class _DigitalTwinAvatarCardState extends State<DigitalTwinAvatarCard> {
  bool _showGreeting = false;

  void _handleAvatarTap() {
    setState(() => _showGreeting = true);
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _showGreeting = false);
    });
  }

  Color _parseColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auraColor = _parseColor(widget.visualState.auraColorHex);
    final twinLabel = TwinAvatarPortrait.semanticLabelForAppearance(
      widget.characterPreference,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF18273E), Color(0xFF121E32)]
              : const [Color(0xFFFBFEFF), Color(0xFFEDF5FE)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? const Color(0xFF2F486E).withOpacity(0.55)
              : Colors.white.withOpacity(0.92),
          width: 1.2,
        ),
        boxShadow: isDark ? AppColors.darkSoftShadow : AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Stage & Level
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DIGITAL TWIN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.visualState.stageName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : const Color(0xFF24243A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Stage ${widget.visualState.stage} / 4',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            size: 13, color: Color(0xFFD97706)),
                        const SizedBox(width: 4),
                        Text(
                          'Lvl ${widget.levelInfo.level}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Realistic Interactive 3D Digital Twin Stage
          Twin3DViewerWidget(
            appearance: widget.characterPreference,
            moodLabel: widget.visualState.resonanceLabel,
            stage: widget.visualState.stage,
            auraColor: auraColor,
            height: 272,
            initialFraming: 'upper',
            showDetailedControls: false,
          ),
          if (_showGreeting) ...[
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF24243A),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  '"I\'m here with you today."',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Read-only Twin Identity Pill (locked from registration gender)
          Center(
            child: GestureDetector(
              onTap: _handleAvatarTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.11),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 14,
                      color: AppColors.primaryDark,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$twinLabel • ✨ ${widget.levelInfo.currentXP} XP',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.primaryLight
                              : AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Stage Narrative Description
          Text(
            widget.visualState.stageDescription,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? AppColors.darkTextSecondary : const Color(0xFF6B7280),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),

          // Resonance strip
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: auraColor,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.visualState.resonanceLabel,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : const Color(0xFF4B5563),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${widget.checkinsCount} check-ins)',
                style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Evolution Progress Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Next Stage',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextSecondary : const Color(0xFF4B5563),
                ),
              ),
              Flexible(
                child: Text(
                  widget.visualState.nextStageThresholdText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 11, color: AppColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: widget.visualState.stageProgressPercent / 100.0,
              backgroundColor: isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB),
              valueColor: AlwaysStoppedAnimation<Color>(auraColor),
              minHeight: 8,
            ),
          ),
          if (widget.onOpenProfile != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.onOpenProfile,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.hub_rounded, size: 15),
                label: const Text(
                  'Twin Telemetry & Model →',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

