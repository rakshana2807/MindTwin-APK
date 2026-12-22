import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../../../providers/app_providers.dart';
import '../theme/senior_colors.dart';
import '../theme/senior_text_styles.dart';
import '../widgets/senior_widgets.dart';

class SeniorMindyVoiceScreen extends ConsumerStatefulWidget {
  const SeniorMindyVoiceScreen({super.key});

  @override
  ConsumerState<SeniorMindyVoiceScreen> createState() =>
      _SeniorMindyVoiceScreenState();
}

class _SeniorMindyVoiceScreenState
    extends ConsumerState<SeniorMindyVoiceScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SpeechToText _speech = SpeechToText();
  bool _isListening = false;
  String? _voiceStatus;

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    if (_isListening) _speech.stop();
    super.dispose();
  }

  Future<void> _send([String? override]) async {
    final msg = (override ?? _textController.text).trim();
    if (msg.isEmpty || ref.read(mindyChatProvider).isTyping) return;
    if (override == null) _textController.clear();
    await ref.read(mindyChatProvider.notifier).sendMessage(msg);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() {
          _isListening = false;
          _voiceStatus = null;
        });
      }
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if (mounted && (s == 'done' || s == 'notListening')) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _isListening = false;
              _voiceStatus =
                  'Microphone not available here. You can type below anytime.';
            });
          }
        },
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _voiceStatus =
              'Microphone not available here. You can type below anytime.';
        });
        return;
      }
      setState(() {
        _isListening = true;
        _voiceStatus = 'Listening to you...';
      });
      await _speech.listen(
        onResult: (r) {
          if (!mounted) return;
          setState(() {
            _textController.text = r.recognizedWords;
            _textController.selection = TextSelection.fromPosition(
              TextPosition(offset: _textController.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isListening = false;
          _voiceStatus =
              'Microphone not available here. You can type below anytime.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(mindyChatProvider);
    final messages = chat.messages;
    final mindyReplies = messages.where((m) => !m.isUser).toList();
    final lastMindy = mindyReplies.isNotEmpty ? mindyReplies.last : null;

    return Scaffold(
      backgroundColor: SeniorColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 96),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Voice-First Header Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          SeniorColors.gradientStart,
                          SeniorColors.gradientEnd,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: _toggleMic,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              border: Border.all(
                                color: _isListening
                                    ? SeniorColors.deepOrange
                                    : Colors.white,
                                width: 3,
                              ),
                            ),
                            child: Icon(
                              _isListening
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded,
                              size: 32,
                              color: SeniorColors.primaryOrange,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mindy Voice Assistant',
                                style: SeniorTextStyles.heading(
                                  18,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                _isListening
                                    ? 'Listening...'
                                    : (chat.isTyping
                                        ? 'Mindy is thinking...'
                                        : 'Tap mic to speak or type below'),
                                style: SeniorTextStyles.body(
                                  13.5,
                                  color: Colors.white.withOpacity(0.92),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Repeat Last Reply',
                          onPressed: lastMindy == null
                              ? null
                              : () => ref
                                  .read(mindyChatProvider.notifier)
                                  .speak(lastMindy.text),
                          icon: const Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Language Switcher
                  Row(
                    children: [
                      for (final lang in const ['English', 'Tamil', 'Tanglish'])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () => ref
                                  .read(mindyChatProvider.notifier)
                                  .setLanguage(lang),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: chat.selectedLanguage == lang
                                      ? SeniorColors.primaryOrange
                                      : SeniorColors.whiteCard,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: chat.selectedLanguage == lang
                                        ? SeniorColors.primaryOrange
                                        : SeniorColors.border,
                                  ),
                                ),
                                child: Text(
                                  lang == 'Tamil' ? 'தமிழ்' : lang,
                                  textAlign: TextAlign.center,
                                  style: SeniorTextStyles.label(
                                    13,
                                    color: chat.selectedLanguage == lang
                                        ? Colors.white
                                        : SeniorColors.deepOrange,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Conversation History
                  Expanded(
                    child: ListView.separated(
                      controller: _scrollController,
                      itemCount: messages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final m = messages[index];
                        return Align(
                          alignment: m.isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 340),
                            child: SeniorClayCard(
                              padding: const EdgeInsets.all(14),
                              backgroundColor: m.isUser
                                  ? SeniorColors.lightOrangeSurface
                                  : SeniorColors.whiteCard,
                              borderColor: m.isUser
                                  ? SeniorColors.secondaryBorder
                                  : SeniorColors.border,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.text,
                                    style: SeniorTextStyles.body(
                                      15.5,
                                      color: SeniorColors.primaryText,
                                    ),
                                  ),
                                  if (!m.isUser) ...[
                                    const SizedBox(height: 6),
                                    GestureDetector(
                                      onTap: () => ref
                                          .read(mindyChatProvider.notifier)
                                          .speak(m.text),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.volume_up_rounded,
                                            size: 18,
                                            color: SeniorColors.primaryOrange,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Read Aloud',
                                            style: SeniorTextStyles.label(13),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  if (_voiceStatus != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _voiceStatus!,
                      style: SeniorTextStyles.label(
                        12.5,
                        color: SeniorColors.darkOrange,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),

                  // Text Input Fallback
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          style: SeniorTextStyles.body(
                            15.5,
                            color: SeniorColors.primaryText,
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Or type your message here...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SeniorIconButton(
                        icon: Icons.send_rounded,
                        tooltip: 'Send',
                        backgroundColor: SeniorColors.primaryOrange,
                        iconColor: Colors.white,
                        onTap: () => _send(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
