import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../domain/chat_message_model.dart';

class ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onSpeakTap;
  final VoidCallback? onRetryTap;
  final Function(String activityId)? onLaunchActivity;

  const ChatBubble({
    super.key,
    required this.message,
    this.onSpeakTap,
    this.onRetryTap,
    this.onLaunchActivity,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = IcyNeumorphicPalette(isDark);
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(right: 8, bottom: 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [p.accentBlueLight, p.accentBlue, p.accentBlueDeep],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: p.softOrbShadows,
              ),
              child: const Icon(Icons.spa_rounded, size: 18, color: Colors.white),
            ),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isUser
                      ? [p.accentBlueLight, p.accentBlue, p.accentBlueDeep]
                      : [p.cardTop, p.cardBottom],
                ),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isUser ? 20 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 20),
                ),
                border: !isUser
                    ? Border.all(color: p.rimBorder, width: 1.1)
                    : Border.all(
                        color: Colors.white.withOpacity(0.28),
                        width: 1.0,
                      ),
                boxShadow: isUser
                    ? [
                        BoxShadow(
                          color: p.accentBlue.withOpacity(0.28),
                          offset: const Offset(0, 6),
                          blurRadius: 16,
                        ),
                      ]
                    : p.elevatedShadows,
              ),
              child: Column(
                crossAxisAlignment:
                    isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.45,
                      color: isUser
                          ? Colors.white
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary),
                    ),
                  ),

                  // Interactive Suggested Practice Card
                  if (!isUser && message.suggestedActivityId != null) ...[
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () {
                        if (onLaunchActivity != null) {
                          onLaunchActivity!(message.suggestedActivityId!);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: p.accentBlue.withOpacity(isDark ? 0.2 : 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: p.accentBlue.withOpacity(0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_circle_fill_rounded,
                              color: p.accentBlue,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Start ${message.suggestedActivityTitle ?? "Practice"}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: p.accentBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        DateFormatter.formatTime(message.timestamp),
                        style: TextStyle(
                          fontSize: 10,
                          color: isUser ? Colors.white70 : AppColors.textMuted,
                        ),
                      ),
                      if (!isUser && message.sourceLabel != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: message.provider == 'connection-error'
                                ? AppColors.errorRed.withOpacity(0.14)
                                : (message.isFallback
                                    ? AppColors.warningOrange.withOpacity(0.15)
                                    : AppColors.primary.withOpacity(0.12)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            message.sourceLabel!,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: message.provider == 'connection-error'
                                  ? AppColors.errorRed
                                  : (message.isFallback
                                      ? const Color(0xFFD97706)
                                      : AppColors.primary),
                            ),
                          ),
                        ),
                      if (!isUser &&
                          message.provider == 'connection-error' &&
                          onRetryTap != null)
                        GestureDetector(
                          onTap: onRetryTap,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.errorRed.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.refresh_rounded,
                                  size: 12,
                                  color: AppColors.errorRed,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Retry',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.errorRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (!isUser && onSpeakTap != null)
                        GestureDetector(
                          onTap: onSpeakTap,
                          child: const Icon(
                            Icons.volume_up_rounded,
                            size: 15,
                            color: AppColors.primary,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
