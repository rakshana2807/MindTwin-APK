import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/api/api_client.dart';
import '../../../activities/domain/activity_models.dart';
import '../../../activities/presentation/widgets/activity_modal_sheet.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/language_selector_sheet.dart';
import '../widgets/suggested_prompts_row.dart';
import '../widgets/voice_input_button.dart';

class MindyChatScreen extends ConsumerStatefulWidget {
  const MindyChatScreen({super.key});

  @override
  ConsumerState<MindyChatScreen> createState() => _MindyChatScreenState();
}

class _MindyChatScreenState extends ConsumerState<MindyChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage([String? textToSend]) {
    final text = textToSend ?? _textController.text;
    if (text.trim().isEmpty) return;

    ref.read(mindyChatProvider.notifier).sendMessage(text);
    _textController.clear();
    _scrollToBottom();
  }

  void _openLanguageSelector(String currentLang) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => LanguageSelectorSheet(
        currentLanguage: currentLang,
        onSelected: (newLang) {
          ref.read(mindyChatProvider.notifier).setLanguage(newLang);
        },
      ),
    );
  }

  void _openActivity(String activityId) {
    final activity = resolveCatalogActivityById(activityId);
    final currentHistory =
        ref.read(activityHistoryProvider).value ?? const [];
    final stats = ActivityGameStats.fromRecords(activity.id, currentHistory);
    final capReached = HealthyRewardPolicy.isDailyCapReached(currentHistory);
    final progress = ref.read(gameProgressProvider)[activity.id];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ActivityModalSheet(
        activity: activity,
        initialStats: stats,
        initialGameProgress: progress,
        onLevelUnlocked: (lvl) => ref
            .read(gameProgressProvider.notifier)
            .unlockLevel(activity.id, lvl),
        isDailyXpCapReached: capReached,
        onComplete: (record) async {
          final xpEarned = await ref
              .read(activityHistoryProvider.notifier)
              .logCompletion(record);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                xpEarned > 0
                    ? '${activity.title} completed! (+$xpEarned XP)'
                    : '${activity.title} completed! (Free Mindful Play)',
              ),
              backgroundColor: const Color(0xFF10B981),
            ),
          );
        },
        onClose: () => Navigator.pop(ctx),
      ),
    );
  }

  Widget _buildAiStatusStrip(
    BuildContext context,
    String? provider,
    bool isDark, {
    bool isConnecting = false,
    String? failureCategory,
  }) {
    final bool isLive = !isConnecting &&
        ((provider != null && provider.startsWith('fastapi-')) ||
            provider == 'gemini-direct');
    final bool isConnectionError =
        !isConnecting && provider == 'connection-error';
    final bool isConfigRequired = !isConnecting &&
        provider == 'offline-fallback' &&
        failureCategory == 'missing_key';
    final bool isOffline =
        !isConnecting && provider == 'offline-fallback' && !isConfigRequired;

    final Color badgeColor = isConnecting
        ? AppColors.primary
        : (isLive
            ? const Color(0xFF10B981)
            : (isConnectionError
                ? AppColors.errorRed
                : ((isOffline || isConfigRequired)
                    ? const Color(0xFFD97706)
                    : AppColors.primary)));
    final String statusText = isConnecting
        ? 'Connecting to Live AI...'
        : (isLive
            ? 'Live Mindy AI (${provider == 'gemini-direct' ? 'Direct Gemini' : 'Backend AI'})'
            : (isConnectionError
                ? 'Connection Error • Check Network or Retry'
                : (isConfigRequired
                    ? (!kDebugMode && !ApiClient.hasConfiguredProductionBackend
                        ? 'Configuration Required • Backend Not Configured'
                        : 'Configuration Required • Tap Configure for Live AI')
                    : (isOffline
                        ? (failureCategory == 'backend_unreachable'
                            ? 'Offline Companion Mode • Backend Unreachable'
                            : 'Offline Companion Mode • Tap Configure for Live AI')
                        : 'AI Ready (Online + Offline Safety Fallback)'))));

    return InkWell(
      onTap: (isOffline || isConfigRequired || isConnectionError)
          ? () => context.push('/profile')
          : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: badgeColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isConnecting
                  ? Icons.sync_rounded
                  : (isLive
                      ? Icons.cloud_done_rounded
                      : (isConnectionError
                          ? Icons.error_outline_rounded
                          : (isConfigRequired
                              ? Icons.vpn_key_outlined
                              : (isOffline
                                  ? Icons.cloud_off_rounded
                                  : Icons.auto_awesome_rounded)))),
              size: 12,
              color: badgeColor,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                statusText,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : badgeColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCrisisHelpDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.health_and_safety_rounded, color: AppColors.errorRed),
            SizedBox(width: 8),
            Text('Crisis & Emergency Help'),
          ],
        ),
        content: const SingleChildScrollView(
          child: Text(
            AppConstants.crisisHelpText,
            style: TextStyle(fontSize: 13.5, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(mindyChatProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = IcyNeumorphicPalette(isDark);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        backgroundColor: p.cardTop.withOpacity(0.92),
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [p.accentBlueLight, p.accentBlue, p.accentBlueDeep],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: p.softOrbShadows,
              ),
              child: const Icon(Icons.spa_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.mindyName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    '${AppStrings.mindyRole} • ${chatState.selectedLanguage}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.translate_rounded, color: p.accentBlue),
            tooltip: 'Change Language',
            onPressed: () => _openLanguageSelector(chatState.selectedLanguage),
          ),
          IconButton(
            icon: const Icon(Icons.emergency_outlined, color: AppColors.errorRed),
            tooltip: 'Emergency Help',
            onPressed: _showCrisisHelpDialog,
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: p.textPrimary),
            onSelected: (val) {
              if (val == 'clear') {
                ref.read(mindyChatProvider.notifier).clearChat();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Clear Chat'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Ethical & Safety Notice Bar + AI Mode Status
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: p.cardTop.withOpacity(0.84),
                  border: Border(
                    bottom: BorderSide(color: p.divider, width: 1),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Mindy is an empathetic wellness assistant, not a licensed clinician or therapist.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: p.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildAiStatusStrip(
                      context,
                      chatState.lastAiProvider,
                      isDark,
                      isConnecting: chatState.isTyping,
                      failureCategory: chatState.lastFailureCategory,
                    ),
                  ],
                ),
              ),
            if (chatState.voiceError != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                color: AppColors.warningOrange.withOpacity(0.14),
                child: Text(
                  chatState.voiceError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB45309),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            // Message List
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                itemCount: chatState.messages.length,
                itemBuilder: (context, index) {
                  final msg = chatState.messages[index];
                  return ChatBubble(
                    message: msg,
                    onSpeakTap: () {
                      ref.read(mindyChatProvider.notifier).speak(msg.text);
                    },
                    onRetryTap: msg.provider == 'connection-error'
                        ? () => ref
                            .read(mindyChatProvider.notifier)
                            .retryLastFailedMessage()
                        : null,
                    onLaunchActivity: _openActivity,
                  );
                },
              ),
            ),
            // Typing Indicator
            if (chatState.isTyping)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? AppColors.darkDivider : AppColors.divider,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Mindy is reflecting...',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            // Quick suggested prompts
            SuggestedPromptsRow(
              language: chatState.selectedLanguage,
              onSelectPrompt: (p) => _sendMessage(p),
            ),
            // Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [p.cardTop, p.cardBottom],
                ),
                border: Border(
                  top: BorderSide(color: p.rimBorder, width: 1.1),
                ),
                boxShadow: p.elevatedShadows,
              ),
              child: Row(
                children: [
                  VoiceInputButton(
                    isListening: chatState.isListening,
                    onTap: () async {
                      if (chatState.isListening) {
                        ref.read(mindyChatProvider.notifier).stopVoiceInput();
                      } else {
                        final ok = await ref
                            .read(mindyChatProvider.notifier)
                            .startVoiceInput((spoken) {
                          _textController.text = spoken;
                        });
                        if (!ok && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Microphone permission or speech recognition unavailable.',
                              ),
                              backgroundColor: AppColors.warningOrange,
                            ),
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: p.inputFill,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: p.inputBorder, width: 1.1),
                      ),
                      child: TextField(
                        controller: _textController,
                        onSubmitted: (_) => _sendMessage(),
                        style: TextStyle(
                          fontSize: 14.5,
                          color: p.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: chatState.isListening
                              ? 'Listening... Speak now'
                              : 'Talk with Mindy...',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: chatState.isListening
                                ? AppColors.errorRed
                                : p.textMuted,
                          ),
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => _sendMessage(),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            p.accentBlueLight,
                            p.accentBlue,
                            p.accentBlueDeep,
                          ],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: p.accentBlue.withOpacity(0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

