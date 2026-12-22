import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/mood_assessment_models.dart';

class DynamicAnswerRenderer extends StatefulWidget {
  final AdaptiveQuestion question;
  final bool isLoading;
  final ValueChanged<String> onSubmitAnswer;
  final VoidCallback onSkipQuestion;

  const DynamicAnswerRenderer({
    super.key,
    required this.question,
    required this.isLoading,
    required this.onSubmitAnswer,
    required this.onSkipQuestion,
  });

  @override
  State<DynamicAnswerRenderer> createState() => _DynamicAnswerRendererState();
}

class _DynamicAnswerRendererState extends State<DynamicAnswerRenderer> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _optionalNoteController = TextEditingController();
  final SpeechToText _speech = SpeechToText();
  double _sliderValue = 5.0;
  int _swipeIndex = 0;
  double _swipeDragX = 0.0;
  String? _selectedWheelEmotion;
  double _wheelAngle = 0.0;
  int _selectedTimelineIndex = 0;
  String? _selectedActivity;
  String? _selected3DEmotion;
  double _rotX = 0.2;
  double _rotY = 0.0;
  bool _showOptionalNote = false;
  bool _isListening = false;
  String? _voiceStatus;
  bool _submitted = false;

  @override
  void didUpdateWidget(covariant DynamicAnswerRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.question != widget.question.question ||
        oldWidget.question.answerType != widget.question.answerType) {
      _stopListening();
      _textController.clear();
      _optionalNoteController.clear();
      _sliderValue = 5.0;
      _swipeIndex = 0;
      _swipeDragX = 0.0;
      _selectedWheelEmotion = null;
      _wheelAngle = 0.0;
      _selectedTimelineIndex = 0;
      _selectedActivity = null;
      _selected3DEmotion = null;
      _showOptionalNote = false;
      _voiceStatus = null;
      _submitted = false;
    } else if (!widget.isLoading && oldWidget.isLoading) {
      _submitted = false;
    }
  }

  @override
  void dispose() {
    _stopListening();
    _textController.dispose();
    _optionalNoteController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (widget.isLoading || _submitted) return;
    if (_isListening) {
      await _stopListening();
      return;
    }
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (!mounted) return;
          setState(() {
            _isListening = false;
            _voiceStatus = 'Voice unavailable here. Type below instead.';
          });
        },
      );
      if (!mounted) return;
      if (!available) {
        setState(() {
          _isListening = false;
          _voiceStatus = 'Voice unavailable here. Type below instead.';
        });
        return;
      }
      setState(() {
        _isListening = true;
        _voiceStatus = 'Listening...';
      });
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _textController.text = result.recognizedWords;
            _textController.selection = TextSelection.fromPosition(
              TextPosition(offset: _textController.text.length),
            );
          });
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _voiceStatus = 'Voice unavailable here. Type below instead.';
      });
    }
  }

  Future<void> _stopListening() async {
    if (_isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isListening = false;
          if (_voiceStatus == 'Listening...') _voiceStatus = null;
        });
      }
    }
  }

  void _submitWithOptionalNote(String primaryAnswer) {
    if (widget.isLoading || _submitted) return;
    _submitted = true;
    _stopListening();
    final note = _optionalNoteController.text.trim();
    if (note.isNotEmpty && primaryAnswer != note) {
      widget.onSubmitAnswer('$primaryAnswer — $note');
    } else {
      widget.onSubmitAnswer(primaryAnswer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final q = widget.question;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Column(
        key: ValueKey('${q.question}_${q.answerType.wireValue}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInteractionBody(q, isDark),
          if (q.answerType != AssessmentAnswerType.textInput &&
              q.answerType != AssessmentAnswerType.voice) ...[
            const SizedBox(height: 10),
            if (!_showOptionalNote)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: widget.isLoading
                      ? null
                      : () => setState(() => _showOptionalNote = true),
                  icon: const Icon(Icons.edit_note_rounded, size: 17),
                  label: const Text(
                    'Add an optional note',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              )
            else
              TextField(
                controller: _optionalNoteController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Optional context in your own words...',
                  filled: true,
                  fillColor: isDark ? AppColors.darkSurface : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
          ],
          if (q.allowSkip) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('skip_assessment_question_btn'),
                  onPressed: widget.isLoading || _submitted
                      ? null
                      : () {
                          _submitted = true;
                          _stopListening();
                          widget.onSkipQuestion();
                        },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 44),
                  ),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInteractionBody(AdaptiveQuestion q, bool isDark) {
    switch (q.answerType) {
      case AssessmentAnswerType.intensitySlider:
        return _buildSlider(isDark);
      case AssessmentAnswerType.textInput:
        return _buildTextInput(q, isDark);
      case AssessmentAnswerType.voice:
        return _buildVoiceInput(q, isDark);
      case AssessmentAnswerType.yesNoNotSure:
        return _buildYesNo(q.options, isDark);
      case AssessmentAnswerType.swipeCards:
        return _buildSwipeCards(q.options, isDark);
      case AssessmentAnswerType.timeline:
        return _buildTimeline(q.options, isDark);
      case AssessmentAnswerType.emotionWheel:
        return _buildEmotionWheel(q.options, isDark);
      case AssessmentAnswerType.emoji:
        return _buildEmojiChoices(q.options, isDark);
      case AssessmentAnswerType.activityIllustration:
        return _buildActivityIllustrations(q.options, isDark);
      case AssessmentAnswerType.emotion3d:
        return _buildInteractive3D(q.options, isDark);
      case AssessmentAnswerType.visualCards:
        return _buildVisualCards(q.options, isDark);
    }
  }

  Widget _buildVisualCards(List<String> options, bool isDark) {
    final items = options.isNotEmpty
        ? options
        : const [
            'Friends',
            'Family',
            'Personal achievement',
            'Hobbies',
            'Something unexpected',
          ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.18,
      ),
      itemBuilder: (context, index) {
        final opt = items[index];
        final scene = _SceneVisualMeta.fromOption(opt, index);
        return InkWell(
          onTap: widget.isLoading ? null : () => _submitWithOptionalNote(opt),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scene.accent.withOpacity(0.32)),
              boxShadow: AppColors.softShadow,
              color: isDark ? AppColors.darkCard : Colors.white,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: CustomPaint(
                    painter: _SceneIllustrationPainter(
                      kind: scene.kind,
                      topColor: scene.topColor,
                      bottomColor: scene.bottomColor,
                      accent: scene.accent,
                    ),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.85),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(scene.icon, size: 14, color: scene.accent),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Text(
                    opt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmojiChoices(List<String> options, bool isDark) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: options.map((opt) {
        return InkWell(
          onTap: widget.isLoading ? null : () => _submitWithOptionalNote(opt),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.primary.withOpacity(0.22)),
            ),
            child: Text(
              opt,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildYesNo(List<String> options, bool isDark) {
    final items = options.isNotEmpty ? options : const ['Yes', 'No', 'Not sure'];
    return Row(
      children: items.map((opt) {
        final lower = opt.toLowerCase();
        final color = lower == 'yes'
            ? const Color(0xFF10B981)
            : (lower == 'no' ? const Color(0xFF64748B) : AppColors.primary);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ElevatedButton(
              onPressed:
                  widget.isLoading ? null : () => _submitWithOptionalNote(opt),
              style: ElevatedButton.styleFrom(
                backgroundColor: color.withOpacity(0.14),
                foregroundColor: color,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: color.withOpacity(0.35)),
                ),
              ),
              child: Text(
                opt,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSwipeCards(List<String> options, bool isDark) {
    final items = options.isNotEmpty
        ? options
        : const ['More physical', 'More mental', 'Both', 'Not sure'];
    final safeIdx = _swipeIndex.clamp(0, items.length - 1);
    final nextIdx = (safeIdx + 1) % items.length;
    final current = items[safeIdx];
    final scene = _SceneVisualMeta.fromOption(current, safeIdx);
    final nextScene = _SceneVisualMeta.fromOption(items[nextIdx], nextIdx);

    return Column(
      children: [
        SizedBox(
          height: 210,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (items.length > 1)
                Transform.scale(
                  scale: 0.94,
                  child: Transform.translate(
                    offset: const Offset(0, 10),
                    child: Container(
                      width: double.infinity,
                      height: 185,
                      decoration: BoxDecoration(
                        color: (isDark ? AppColors.darkCard : Colors.white)
                            .withOpacity(0.75),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: nextScene.accent.withOpacity(0.2),
                        ),
                      ),
                    ),
                  ),
                ),
              GestureDetector(
                onHorizontalDragUpdate: (d) {
                  setState(() => _swipeDragX += d.delta.dx);
                },
                onHorizontalDragEnd: (d) {
                  final vx = d.primaryVelocity ?? 0;
                  if (_swipeDragX < -55 || vx < -320) {
                    setState(() {
                      _swipeIndex = (safeIdx + 1) % items.length;
                      _swipeDragX = 0;
                    });
                  } else if (_swipeDragX > 55 || vx > 320) {
                    setState(() {
                      _swipeIndex = (safeIdx - 1 + items.length) % items.length;
                      _swipeDragX = 0;
                    });
                  } else {
                    setState(() => _swipeDragX = 0);
                  }
                },
                onTap: widget.isLoading
                    ? null
                    : () => _submitWithOptionalNote(current),
                child: AnimatedContainer(
                  duration: Duration(milliseconds: _swipeDragX == 0 ? 220 : 0),
                  transform: Matrix4.identity()
                    ..translate(_swipeDragX, 0.0)
                    ..rotateZ((_swipeDragX / 360).clamp(-0.18, 0.18)),
                  width: double.infinity,
                  height: 190,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: scene.accent.withOpacity(0.38),
                      width: 1.5,
                    ),
                    boxShadow: AppColors.softShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: CustomPaint(
                          painter: _SceneIllustrationPainter(
                            kind: scene.kind,
                            topColor: scene.topColor,
                            bottomColor: scene.bottomColor,
                            accent: scene.accent,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.28),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${safeIdx + 1} / ${items.length}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Icon(scene.icon, color: Colors.white, size: 22),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          current,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () => setState(() =>
                  _swipeIndex = (safeIdx - 1 + items.length) % items.length),
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: 'Previous card',
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                onPressed: widget.isLoading
                    ? null
                    : () => _submitWithOptionalNote(current),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Choose This'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () =>
                  setState(() => _swipeIndex = (safeIdx + 1) % items.length),
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: 'Next card',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSlider(bool isDark) {
    final rounded = _sliderValue.round().clamp(1, 10);
    final dialColor = rounded <= 3
        ? const Color(0xFF10B981)
        : (rounded <= 7 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
    final intensityLabel =
        rounded <= 3 ? 'Gentle' : (rounded <= 7 ? 'Moderate' : 'Intense');

    void updateFromOffset(Offset localPos, Size size) {
      final center = Offset(size.width / 2, size.height / 2);
      final dx = localPos.dx - center.dx;
      final dy = localPos.dy - center.dy;
      var angle = math.atan2(dy, dx);
      // Map 135 deg (bottom-left) clockwise to 405 deg (bottom-right) -> 270 deg sweep
      var deg = (angle * 180 / math.pi);
      if (deg < 0) deg += 360;
      double relative = deg - 135;
      if (relative < 0) relative += 360;
      if (relative > 270) {
        relative = relative < 315 ? 270 : 0;
      }
      final val = (1 + (relative / 270) * 9).clamp(1.0, 10.0);
      setState(() => _sliderValue = val);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: dialColor.withOpacity(0.32)),
      ),
      child: Column(
        children: [
          const Text(
            'Drag around the dial (1–10)',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const dialSize = 200.0;
              return GestureDetector(
                onPanStart: (d) =>
                    updateFromOffset(d.localPosition, const Size(dialSize, dialSize)),
                onPanUpdate: (d) =>
                    updateFromOffset(d.localPosition, const Size(dialSize, dialSize)),
                onTapDown: (d) =>
                    updateFromOffset(d.localPosition, const Size(dialSize, dialSize)),
                child: SizedBox(
                  width: dialSize,
                  height: dialSize,
                  child: CustomPaint(
                    painter: _IntensityDialPainter(
                      value: _sliderValue,
                      color: dialColor,
                      isDark: isDark,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$rounded',
                            style: TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.w900,
                              color: dialColor,
                            ),
                          ),
                          Text(
                            intensityLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: widget.isLoading
                  ? null
                  : () => _submitWithOptionalNote('$rounded/10'),
              child: Text('Confirm Intensity ($rounded/10)'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(List<String> options, bool isDark) {
    final items = options.isNotEmpty
        ? options
        : const ['Morning', 'Afternoon', 'Evening', 'Night'];
    final safeIdx = _selectedTimelineIndex.clamp(0, items.length - 1);
    final progress =
        items.length <= 1 ? 0.5 : safeIdx / (items.length - 1).toDouble();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withOpacity(0.24)),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 120,
              width: double.infinity,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: progress, end: progress),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (context, animProg, _) {
                  return CustomPaint(
                    painter: _DaySkyTimelinePainter(progress: animProg),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            items[safeIdx],
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      onTap: () => setState(() => _selectedTimelineIndex = i),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                          color: safeIdx == i
                              ? AppColors.primary
                              : AppColors.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: safeIdx == i
                                ? AppColors.primary
                                : AppColors.primary.withOpacity(0.22),
                          ),
                        ),
                        child: Text(
                          items[i],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: safeIdx == i
                                ? Colors.white
                                : (isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: widget.isLoading
                  ? null
                  : () => _submitWithOptionalNote(items[safeIdx]),
              child: Text('Select "${items[safeIdx]}"'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmotionWheel(List<String> options, bool isDark) {
    final items = options.isNotEmpty
        ? options
        : const [
            'Hopeful',
            'Worried',
            'Calm',
            'Overwhelmed',
            'Grateful',
            'Uncertain',
          ];
    final segAngle = (2 * math.pi) / items.length;
    // Top pointer is at -pi/2; determine which slice is under the pointer
    final normalizedTop =
        ((-math.pi / 2 - _wheelAngle) % (2 * math.pi) + 2 * math.pi) %
            (2 * math.pi);
    final pointerIdx = (normalizedTop / segAngle).floor() % items.length;
    final activeEmotion = _selectedWheelEmotion ?? items[pointerIdx];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withOpacity(0.22)),
      ),
      child: Column(
        children: [
          const Text(
            'Spin the wheel or tap a slice',
            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          const Icon(
            Icons.arrow_drop_down_rounded,
            size: 28,
            color: AppColors.primary,
          ),
          GestureDetector(
            onPanUpdate: (d) {
              setState(() {
                _wheelAngle += (d.delta.dx - d.delta.dy) * 0.014;
                final norm =
                    ((-math.pi / 2 - _wheelAngle) % (2 * math.pi) + 2 * math.pi) %
                        (2 * math.pi);
                final idx = (norm / segAngle).floor() % items.length;
                _selectedWheelEmotion = items[idx];
              });
            },
            onTapUp: (d) {
              const size = 210.0;
              final dx = d.localPosition.dx - size / 2;
              final dy = d.localPosition.dy - size / 2;
              final tapAngle =
                  ((math.atan2(dy, dx) - _wheelAngle) % (2 * math.pi) +
                          2 * math.pi) %
                      (2 * math.pi);
              final idx = (tapAngle / segAngle).floor() % items.length;
              setState(() {
                _selectedWheelEmotion = items[idx];
                _wheelAngle = -math.pi / 2 - (idx + 0.5) * segAngle;
              });
            },
            child: SizedBox(
              width: 210,
              height: 210,
              child: CustomPaint(
                painter: _EmotionWheelPainter(
                  items: items,
                  rotation: _wheelAngle,
                  selectedLabel: activeEmotion,
                ),
                child: Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? AppColors.darkCard : Colors.white,
                      boxShadow: AppColors.softShadow,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      activeEmotion,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: widget.isLoading
                  ? null
                  : () => _submitWithOptionalNote(activeEmotion),
              child: Text('Select "$activeEmotion"'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityIllustrations(List<String> options, bool isDark) {
    final items = options.isNotEmpty
        ? options
        : const ['Music', 'Nature', 'Rest', 'Creative', 'Talk to someone'];
    final palette = [
      const Color(0xFF8B5CF6),
      const Color(0xFF10B981),
      const Color(0xFF0EA5E9),
      const Color(0xFFF59E0B),
      const Color(0xFFEC4899),
    ];

    IconData iconFor(String label, int idx) {
      final l = label.toLowerCase();
      if (l.contains('music') || l.contains('sound')) return Icons.music_note_rounded;
      if (l.contains('nature') || l.contains('walk')) return Icons.park_rounded;
      if (l.contains('rest') || l.contains('sleep') || l.contains('breath')) {
        return Icons.bedtime_rounded;
      }
      if (l.contains('creat') || l.contains('draw') || l.contains('journal')) {
        return Icons.palette_rounded;
      }
      if (l.contains('talk') || l.contains('friend') || l.contains('someone')) {
        return Icons.forum_rounded;
      }
      const fallbacks = [
        Icons.music_note_rounded,
        Icons.park_rounded,
        Icons.bedtime_rounded,
        Icons.palette_rounded,
        Icons.forum_rounded,
      ];
      return fallbacks[idx % fallbacks.length];
    }

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 14,
          children: [
            for (int i = 0; i < items.length; i++)
              GestureDetector(
                onTap: widget.isLoading
                    ? null
                    : () => setState(() => _selectedActivity = items[i]),
                child: AnimatedScale(
                  scale: _selectedActivity == items[i] ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    width: 102,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.3, -0.35),
                        colors: [
                          Colors.white.withOpacity(0.92),
                          palette[i % palette.length].withOpacity(
                            _selectedActivity == items[i] ? 0.36 : 0.16,
                          ),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: _selectedActivity == items[i]
                            ? palette[i % palette.length]
                            : palette[i % palette.length].withOpacity(0.32),
                        width: _selectedActivity == items[i] ? 2.2 : 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: palette[i % palette.length].withOpacity(
                            _selectedActivity == items[i] ? 0.35 : 0.12,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: palette[i % palette.length],
                          child: Icon(
                            iconFor(items[i], i),
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          items[i],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: widget.isLoading || _selectedActivity == null
                ? null
                : () => _submitWithOptionalNote(_selectedActivity!),
            child: Text(
              _selectedActivity == null
                  ? 'Tap an activity object'
                  : 'Try "$_selectedActivity"',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextInput(AdaptiveQuestion q, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (q.options.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: q.options.map((opt) {
              return ActionChip(
                label: Text(
                  opt,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                side: BorderSide(color: AppColors.primary.withOpacity(0.25)),
                onPressed: widget.isLoading
                    ? null
                    : () => _submitWithOptionalNote(opt),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const Key('adaptive_text_input_field'),
                controller: _textController,
                maxLines: 3,
                minLines: 1,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) {
                  final txt = _textController.text.trim();
                  if (txt.isNotEmpty) _submitWithOptionalNote(txt);
                },
                decoration: InputDecoration(
                  hintText: 'Type your thoughts...',
                  filled: true,
                  fillColor: isDark ? AppColors.darkCard : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            if (q.allowVoice) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton.filledTonal(
                  key: const Key('adaptive_voice_mic_btn'),
                  onPressed: widget.isLoading ? null : _toggleListening,
                  icon: Icon(
                    _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                    color: _isListening ? Colors.redAccent : AppColors.primary,
                  ),
                  tooltip: _isListening ? 'Stop listening' : 'Speak answer',
                ),
              ),
            ],
          ],
        ),
        if (_voiceStatus != null) ...[
          const SizedBox(height: 6),
          Text(
            _voiceStatus!,
            style: TextStyle(
              fontSize: 12,
              color: _isListening ? AppColors.primary : AppColors.textMuted,
            ),
          ),
        ],
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            key: const Key('adaptive_text_submit_btn'),
            onPressed: widget.isLoading
                ? null
                : () {
                    final txt = _textController.text.trim();
                    _submitWithOptionalNote(
                      txt.isEmpty ? 'Prefer not to say' : txt,
                    );
                  },
            child: const Text('Send'),
          ),
        ),
      ],
    );
  }

  Widget _buildVoiceInput(AdaptiveQuestion q, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (_isListening ? Colors.redAccent : AppColors.primary)
              .withOpacity(0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: InkWell(
              key: const Key('voice_primary_mic_btn'),
              onTap: widget.isLoading ? null : _toggleListening,
              borderRadius: BorderRadius.circular(36),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isListening
                      ? Colors.redAccent.withOpacity(0.15)
                      : AppColors.primary.withOpacity(0.12),
                  border: Border.all(
                    color: _isListening ? Colors.redAccent : AppColors.primary,
                    width: 2,
                  ),
                ),
                child: Icon(
                  _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 32,
                  color: _isListening ? Colors.redAccent : AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _voiceStatus ?? 'Tap mic to speak, or type below',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _isListening ? Colors.redAccent : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('adaptive_voice_fallback_field'),
            controller: _textController,
            maxLines: 2,
            minLines: 1,
            decoration: InputDecoration(
              hintText: 'Or type a quick reply...',
              filled: true,
              fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: widget.isLoading
                  ? null
                  : () {
                      final txt = _textController.text.trim();
                      _submitWithOptionalNote(
                        txt.isEmpty ? 'Prefer not to say' : txt,
                      );
                    },
              child: const Text('Continue'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractive3D(List<String> options, bool isDark) {
    final items = options.isNotEmpty
        ? options
        : const ['Peace', 'Worry', 'Hope', 'Heavy', 'Light'];
    final palette = [
      const Color(0xFF10B981),
      const Color(0xFF8B5CF6),
      const Color(0xFFF59E0B),
      const Color(0xFF6366F1),
      const Color(0xFF0EA5E9),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withOpacity(0.24)),
      ),
      child: Column(
        children: [
          const Text(
            'Drag to rotate • Tap an object',
            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onPanUpdate: (d) {
              setState(() {
                _rotY += d.delta.dx * 0.015;
                _rotX = (_rotX + d.delta.dy * 0.012).clamp(-0.8, 0.8);
              });
            },
            child: SizedBox(
              height: 175,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cx = constraints.maxWidth / 2;
                  const cy = 88.0;
                  final r = math.min(constraints.maxWidth * 0.34, 72.0);
                  final nodes = <Map<String, dynamic>>[];

                  for (int i = 0; i < items.length; i++) {
                    final angle = (2 * math.pi * i / items.length) + _rotY;
                    final x = r * math.cos(angle);
                    final z = r * math.sin(angle);
                    final y = z * math.sin(_rotX) * 0.7;
                    final depthScale = (0.78 + 0.28 * ((z + r) / (2 * r)))
                        .clamp(0.72, 1.12);
                    nodes.add({
                      'label': items[i],
                      'color': palette[i % palette.length],
                      'x': cx + x,
                      'y': cy + y,
                      'z': z,
                      'scale': depthScale,
                    });
                  }
                  nodes.sort((a, b) => (a['z'] as double).compareTo(b['z'] as double));

                  return Stack(
                    children: nodes.map((n) {
                      final label = n['label'] as String;
                      final color = n['color'] as Color;
                      final scale = n['scale'] as double;
                      final isSelected = _selected3DEmotion == label;
                      final size = 60.0 * scale;
                      return Positioned(
                        left: (n['x'] as double) - size / 2,
                        top: (n['y'] as double) - size / 2,
                        child: GestureDetector(
                          onTap: widget.isLoading
                              ? null
                              : () {
                                  setState(() => _selected3DEmotion = label);
                                },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: size,
                            height: size,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: const Alignment(-0.3, -0.35),
                                colors: [
                                  Colors.white.withOpacity(0.9),
                                  color,
                                  color.withOpacity(0.85),
                                ],
                              ),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.white
                                    : color.withOpacity(0.4),
                                width: isSelected ? 2.5 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withOpacity(isSelected ? 0.5 : 0.25),
                                  blurRadius: isSelected ? 14 : 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5 * scale,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  shadows: const [
                                    Shadow(blurRadius: 3, color: Colors.black38),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: widget.isLoading || _selected3DEmotion == null
                  ? null
                  : () => _submitWithOptionalNote(_selected3DEmotion!),
              child: Text(
                _selected3DEmotion == null
                    ? 'Tap an object above'
                    : 'Continue with "$_selected3DEmotion"',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _SceneKind { friends, family, achievement, hobby, study, surprise }

class _SceneVisualMeta {
  final _SceneKind kind;
  final Color topColor;
  final Color bottomColor;
  final Color accent;
  final IconData icon;

  const _SceneVisualMeta({
    required this.kind,
    required this.topColor,
    required this.bottomColor,
    required this.accent,
    required this.icon,
  });

  factory _SceneVisualMeta.fromOption(String opt, int index) {
    final l = opt.toLowerCase();
    if (l.contains('friend') || l.contains('social') || l.contains('people')) {
      return const _SceneVisualMeta(
        kind: _SceneKind.friends,
        topColor: Color(0xFFFDE68A),
        bottomColor: Color(0xFFF59E0B),
        accent: Color(0xFFD97706),
        icon: Icons.groups_rounded,
      );
    }
    if (l.contains('family') || l.contains('home') || l.contains('relation')) {
      return const _SceneVisualMeta(
        kind: _SceneKind.family,
        topColor: Color(0xFFFBCFE8),
        bottomColor: Color(0xFFF472B6),
        accent: Color(0xFFDB2777),
        icon: Icons.home_rounded,
      );
    }
    if (l.contains('achiev') || l.contains('proud') || l.contains('goal')) {
      return const _SceneVisualMeta(
        kind: _SceneKind.achievement,
        topColor: Color(0xFFA7F3D0),
        bottomColor: Color(0xFF10B981),
        accent: Color(0xFF059669),
        icon: Icons.emoji_events_rounded,
      );
    }
    if (l.contains('stud') || l.contains('work') || l.contains('exam')) {
      return const _SceneVisualMeta(
        kind: _SceneKind.study,
        topColor: Color(0xFFC7D2FE),
        bottomColor: Color(0xFF6366F1),
        accent: Color(0xFF4F46E5),
        icon: Icons.menu_book_rounded,
      );
    }
    if (l.contains('hobby') || l.contains('creat') || l.contains('music')) {
      return const _SceneVisualMeta(
        kind: _SceneKind.hobby,
        topColor: Color(0xFFBAE6FD),
        bottomColor: Color(0xFF0EA5E9),
        accent: Color(0xFF0284C7),
        icon: Icons.palette_rounded,
      );
    }
    const fallbacks = [
      _SceneVisualMeta(
        kind: _SceneKind.surprise,
        topColor: Color(0xFFDDD6FE),
        bottomColor: Color(0xFF8B5CF6),
        accent: Color(0xFF7C3AED),
        icon: Icons.auto_awesome_rounded,
      ),
      _SceneVisualMeta(
        kind: _SceneKind.hobby,
        topColor: Color(0xFFBAE6FD),
        bottomColor: Color(0xFF0EA5E9),
        accent: Color(0xFF0284C7),
        icon: Icons.palette_rounded,
      ),
      _SceneVisualMeta(
        kind: _SceneKind.friends,
        topColor: Color(0xFFFDE68A),
        bottomColor: Color(0xFFF59E0B),
        accent: Color(0xFFD97706),
        icon: Icons.groups_rounded,
      ),
    ];
    return fallbacks[index % fallbacks.length];
  }
}

class _SceneIllustrationPainter extends CustomPainter {
  final _SceneKind kind;
  final Color topColor;
  final Color bottomColor;
  final Color accent;

  _SceneIllustrationPainter({
    required this.kind,
    required this.topColor,
    required this.bottomColor,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final softWhite = Paint()..color = Colors.white.withOpacity(0.28);
    final hillPaint = Paint()..color = accent.withOpacity(0.32);

    // Horizon hills
    final path = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.3,
        size.height * 0.56,
        size.width * 0.65,
        size.height * 0.74,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.82,
        size.width,
        size.height * 0.68,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, hillPaint);

    // Scene-specific focal illustration
    switch (kind) {
      case _SceneKind.friends:
        canvas.drawCircle(
          Offset(size.width * 0.38, size.height * 0.52),
          14,
          softWhite,
        );
        canvas.drawCircle(
          Offset(size.width * 0.58, size.height * 0.48),
          16,
          softWhite,
        );
        break;
      case _SceneKind.family:
        final roof = Path()
          ..moveTo(size.width * 0.32, size.height * 0.58)
          ..lineTo(size.width * 0.50, size.height * 0.34)
          ..lineTo(size.width * 0.68, size.height * 0.58)
          ..close();
        canvas.drawPath(roof, softWhite);
        canvas.drawRect(
          Rect.fromLTWH(
            size.width * 0.38,
            size.height * 0.58,
            size.width * 0.24,
            size.height * 0.24,
          ),
          softWhite,
        );
        break;
      case _SceneKind.achievement:
        final peak = Path()
          ..moveTo(size.width * 0.22, size.height * 0.85)
          ..lineTo(size.width * 0.5, size.height * 0.28)
          ..lineTo(size.width * 0.78, size.height * 0.85)
          ..close();
        canvas.drawPath(peak, softWhite);
        canvas.drawCircle(
          Offset(size.width * 0.5, size.height * 0.24),
          10,
          Paint()..color = Colors.white.withOpacity(0.55),
        );
        break;
      case _SceneKind.study:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(size.width * 0.5, size.height * 0.56),
              width: size.width * 0.42,
              height: size.height * 0.34,
            ),
            const Radius.circular(6),
          ),
          softWhite,
        );
        break;
      case _SceneKind.hobby:
      case _SceneKind.surprise:
        canvas.drawCircle(
          Offset(size.width * 0.32, size.height * 0.36),
          11,
          softWhite,
        );
        canvas.drawCircle(
          Offset(size.width * 0.62, size.height * 0.46),
          18,
          softWhite,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _SceneIllustrationPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.accent != accent;
}

class _IntensityDialPainter extends CustomPainter {
  final double value;
  final Color color;
  final bool isDark;

  _IntensityDialPainter({
    required this.value,
    required this.color,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.4;
    const startAngle = 135 * math.pi / 180;
    const sweepTotal = 270 * math.pi / 180;
    final norm = ((value - 1) / 9).clamp(0.0, 1.0);
    final activeSweep = sweepTotal * norm;

    final trackPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);
    canvas.drawArc(rect, startAngle, activeSweep, false, activePaint);

    // Draw tick marks 1..10
    final tickPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.25)
      ..strokeWidth = 2;
    for (int i = 0; i <= 9; i++) {
      final a = startAngle + (sweepTotal * (i / 9));
      final p1 = Offset(
        center.dx + (radius - 16) * math.cos(a),
        center.dy + (radius - 16) * math.sin(a),
      );
      final p2 = Offset(
        center.dx + (radius - 21) * math.cos(a),
        center.dy + (radius - 21) * math.sin(a),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Draw draggable knob
    final knobAngle = startAngle + activeSweep;
    final knobCenter = Offset(
      center.dx + radius * math.cos(knobAngle),
      center.dy + radius * math.sin(knobAngle),
    );
    canvas.drawCircle(
      knobCenter,
      11,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      knobCenter,
      7,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _IntensityDialPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}

class _DaySkyTimelinePainter extends CustomPainter {
  final double progress;

  _DaySkyTimelinePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final top = Color.lerp(
      const Color(0xFFBAE6FD),
      const Color(0xFF1E1B4B),
      progress,
    )!;
    final bottom = Color.lerp(
      const Color(0xFFFDE68A),
      const Color(0xFF312E81),
      progress,
    )!;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    // Draw horizon arc
    final arcPaint = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final arcRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.92),
      width: size.width * 0.78,
      height: size.height * 1.25,
    );
    canvas.drawArc(arcRect, math.pi, math.pi, false, arcPaint);

    // Celestial orb position along arc
    final angle = math.pi + progress * math.pi;
    final orbX = size.width / 2 + (size.width * 0.39) * math.cos(angle);
    final orbY = size.height * 0.92 + (size.height * 0.625) * math.sin(angle);
    final orbColor = progress > 0.72
        ? const Color(0xFFE2E8F0)
        : const Color(0xFFFBBF24);
    canvas.drawCircle(
      Offset(orbX, orbY),
      18,
      Paint()..color = orbColor.withOpacity(0.3),
    );
    canvas.drawCircle(
      Offset(orbX, orbY),
      11,
      Paint()..color = orbColor,
    );
  }

  @override
  bool shouldRepaint(covariant _DaySkyTimelinePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _EmotionWheelPainter extends CustomPainter {
  final List<String> items;
  final double rotation;
  final String selectedLabel;

  _EmotionWheelPainter({
    required this.items,
    required this.rotation,
    required this.selectedLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final segAngle = (2 * math.pi) / items.length;
    const colors = [
      Color(0xFF10B981),
      Color(0xFF8B5CF6),
      Color(0xFF0EA5E9),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFF6366F1),
    ];

    for (int i = 0; i < items.length; i++) {
      final start = rotation + i * segAngle;
      final isSelected = items[i] == selectedLabel;
      final base = colors[i % colors.length];
      final paint = Paint()
        ..color = isSelected ? base : base.withOpacity(0.68)
        ..style = PaintingStyle.fill;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        segAngle,
        true,
        paint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        segAngle,
        true,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      final mid = start + segAngle / 2;
      final labelPos = Offset(
        center.dx + radius * 0.64 * math.cos(mid),
        center.dy + radius * 0.64 * math.sin(mid),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: items[i],
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 66);
      tp.paint(
        canvas,
        Offset(labelPos.dx - tp.width / 2, labelPos.dy - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmotionWheelPainter oldDelegate) =>
      oldDelegate.rotation != rotation ||
      oldDelegate.selectedLabel != selectedLabel ||
      oldDelegate.items != items;
}
