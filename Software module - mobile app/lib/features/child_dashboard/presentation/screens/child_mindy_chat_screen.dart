import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../../../providers/app_providers.dart';
import '../theme/child_clay_theme.dart';

class ChildMindyChatScreen extends ConsumerStatefulWidget {
  const ChildMindyChatScreen({super.key});

  @override
  ConsumerState<ChildMindyChatScreen> createState() =>
      _ChildMindyChatScreenState();
}

class _ChildMindyChatScreenState extends ConsumerState<ChildMindyChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SpeechToText _speech = SpeechToText();
  bool _isListening = false;
  String? _voiceNotice;

  static const _quickPrompts = [
    'I feel happy today! 😄',
    'I had a tricky day at school 🏫',
    'Help me calm down 🌬️',
    'Tell me a fun fact 🌟',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    if (_isListening) {
      _speech.stop();
    }
    super.dispose();
  }

  void _scrollToBottom() {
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

  Future<void> _send([String? override]) async {
    final text = (override ?? _controller.text).trim();
    if (text.isEmpty || ref.read(mindyChatProvider).isTyping) return;
    if (override == null) _controller.clear();
    _scrollToBottom();
    await ref.read(mindyChatProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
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
              _voiceNotice = 'Voice unavailable here — type your message below.';
            });
          }
        },
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _voiceNotice = 'Voice unavailable here — type your message below.';
        });
        return;
      }
      setState(() {
        _isListening = true;
        _voiceNotice = null;
      });
      await _speech.listen(
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _controller.text = res.recognizedWords;
            _controller.selection = TextSelection.fromPosition(
              TextPosition(offset: _controller.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isListening = false;
          _voiceNotice = 'Voice unavailable here — type your message below.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(mindyChatProvider);
    final messages = chatState.messages;
    final currentLang = chatState.selectedLanguage;

    return Scaffold(
      backgroundColor: ChildClayColors.primaryBg,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 94),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  ChildClayCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    backgroundColor: ChildClayColors.deepPurple,
                    child: Row(
                      children: [
                        const ChildAssetAvatar(
                          assetPath: 'assets/child/mindy_chat.png',
                          size: 46,
                          borderRadius: 23,
                          borderColor: ChildClayColors.cyanAccent,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mindy AI Friend',
                                style: ChildClayText.title(16.5),
                              ),
                              Text(
                                chatState.isTyping
                                    ? 'Thinking with stardust...'
                                    : (chatState.lastAiProvider == 'gemini'
                                        ? 'Live Mindy AI • $currentLang'
                                        : 'Friendly Mode • $currentLang'),
                                style: ChildClayText.label(
                                  11.5,
                                  color: ChildClayColors.cyanAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear Chat',
                          onPressed: () =>
                              ref.read(mindyChatProvider.notifier).clearChat(),
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: ChildClayColors.lavenderText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Language Switcher Pills
                  Row(
                    children: [
                      for (final lang in const ['English', 'Tamil', 'Tanglish'])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: GestureDetector(
                              onTap: () => ref
                                  .read(mindyChatProvider.notifier)
                                  .setLanguage(lang),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: currentLang == lang
                                      ? ChildClayColors.primaryCta
                                      : ChildClayColors.cardBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: currentLang == lang
                                        ? ChildClayColors.cyanAccent
                                        : ChildClayColors.outlineGlow
                                            .withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  lang == 'Tamil' ? 'தமிழ்' : lang,
                                  textAlign: TextAlign.center,
                                  style: ChildClayText.label(
                                    12,
                                    color: currentLang == lang
                                        ? ChildClayColors.whiteText
                                        : ChildClayColors.lavenderText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Messages
                  Expanded(
                    child: ListView.separated(
                      controller: _scrollController,
                      itemCount: messages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isUser = msg.isUser;
                        return Align(
                          alignment: isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 330),
                            child: ChildClayCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              borderRadius: 20,
                              backgroundColor: isUser
                                  ? ChildClayColors.primaryCta
                                  : ChildClayColors.cardBg,
                              borderColor: isUser
                                  ? ChildClayColors.neonPurple
                                  : ChildClayColors.outlineGlow
                                      .withOpacity(0.35),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    msg.text,
                                    style: ChildClayText.body(
                                      14.5,
                                      color: ChildClayColors.whiteText,
                                    ),
                                  ),
                                  if (!isUser) ...[
                                    const SizedBox(height: 6),
                                    GestureDetector(
                                      onTap: () => ref
                                          .read(mindyChatProvider.notifier)
                                          .speak(msg.text),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.volume_up_rounded,
                                            size: 15,
                                            color: ChildClayColors.cyanAccent,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Listen',
                                            style: ChildClayText.label(
                                              11.5,
                                              color: ChildClayColors.cyanAccent,
                                            ),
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

                  if (chatState.lastFailureCategory != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Connection hiccup — Mindy is ready to retry.',
                              style: ChildClayText.label(
                                11.5,
                                color: ChildClayColors.neonPink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(mindyChatProvider.notifier)
                                .retryLastFailedMessage(),
                            child: const Text(
                              'Retry',
                              style: TextStyle(color: ChildClayColors.cyanAccent),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Quick Kid Prompts
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickPrompts.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ActionChip(
                        backgroundColor: ChildClayColors.deepPurple,
                        side: BorderSide(
                          color: ChildClayColors.neonPurple.withOpacity(0.45),
                        ),
                        label: Text(
                          _quickPrompts[i],
                          style: ChildClayText.label(11.5),
                        ),
                        onPressed: () => _send(_quickPrompts[i]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  if (_voiceNotice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        _voiceNotice!,
                        style: ChildClayText.label(
                          11.5,
                          color: ChildClayColors.neonPink,
                        ),
                      ),
                    ),

                  // Input Bar
                  Row(
                    children: [
                      ChildClayIconButton(
                        icon: _isListening
                            ? Icons.mic_rounded
                            : Icons.mic_none_rounded,
                        tooltip: 'Voice Input',
                        iconColor: _isListening
                            ? ChildClayColors.neonPink
                            : ChildClayColors.cyanAccent,
                        onTap: _toggleMic,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          style: const TextStyle(color: Colors.white),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: 'Ask Mindy anything...',
                            hintStyle: const TextStyle(
                              color: ChildClayColors.lavenderText,
                            ),
                            filled: true,
                            fillColor: ChildClayColors.cardBg,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: ChildClayColors.outlineGlow
                                    .withOpacity(0.4),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: ChildClayColors.outlineGlow
                                    .withOpacity(0.4),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ChildClayIconButton(
                        icon: Icons.send_rounded,
                        tooltip: 'Send',
                        iconColor: ChildClayColors.whiteText,
                        backgroundColor: ChildClayColors.primaryCta,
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
