import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../domain/activity_models.dart';
import 'game_hud_widgets.dart';

/// Interactive multi-round Emotion Detective & Empathy Mini-Game.
class EmotionRecognitionWidget extends StatefulWidget {
  final Function(int durationSeconds) onFinish;
  final GameDifficulty difficulty;
  final Function(int durationSeconds, GameResultMetrics metrics)?
      onCompleteWithMetrics;

  const EmotionRecognitionWidget({
    super.key,
    required this.onFinish,
    this.difficulty = GameDifficulty.gentle,
    this.onCompleteWithMetrics,
  });

  @override
  State<EmotionRecognitionWidget> createState() =>
      _EmotionRecognitionWidgetState();
}

class _EmotionRecognitionWidgetState extends State<EmotionRecognitionWidget> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _round = 0;
  int _score = 0;
  int _correctCount = 0;
  String? _selectedEmotion;
  String? _feedback;
  bool _bonusStepDone = false;
  bool _isCompleted = false;

  static const _allScenarios = [
    {
      'emoji': '🥹',
      'cue': 'Soft glistening eyes and a grateful smile after hearing kind words.',
      'answer': 'Moved & Appreciative',
      'options': ['Moved & Appreciative', 'Frustrated', 'Bored'],
      'insight': 'Notice how warmth shows in soft posture and quiet smiles.',
      'supportQuestion': 'What response honors this feeling best?',
      'supportAnswer': 'Share an authentic moment of appreciation together.',
      'supportOptions': [
        'Share an authentic moment of appreciation together.',
        'Quickly change the subject to rush onward.',
      ],
    },
    {
      'emoji': '😮‍💨',
      'cue': 'Long exhale with dropped shoulders right after finishing a big task.',
      'answer': 'Relieved',
      'options': ['Anxious', 'Relieved', 'Confused'],
      'insight': 'Long exhales signal the nervous system settling out of effort.',
      'supportQuestion': 'What helps lock in this sense of relief?',
      'supportAnswer': 'Pause briefly to acknowledge your effort before moving on.',
      'supportOptions': [
        'Pause briefly to acknowledge your effort before moving on.',
        'Immediately judge how fast the next chore will take.',
      ],
    },
    {
      'emoji': '😟',
      'cue': 'Tight brows, fidgeting hands, checking the clock repeatedly.',
      'answer': 'Overwhelmed',
      'options': ['Playful', 'Sleepy', 'Overwhelmed'],
      'insight': 'Gentle grounding or reassurance helps when pace feels rushed.',
      'supportQuestion': 'What kind step eases overwhelm?',
      'supportAnswer': 'Break everything down to just one tiny next action.',
      'supportOptions': [
        'Break everything down to just one tiny next action.',
        'Demand perfection on every item simultaneously.',
      ],
    },
    {
      'emoji': '😌',
      'cue': 'Unhurried gaze, relaxed jaw, steady quiet breathing by a window.',
      'answer': 'Quietly Content',
      'options': ['Quietly Content', 'Restless', 'Irritated'],
      'insight': 'Slow posture and soft eyes reflect nervous-system safety.',
      'supportQuestion': 'How can you savor this steady state?',
      'supportAnswer': 'Notice two sensory details around you with zero rush.',
      'supportOptions': [
        'Notice two sensory details around you with zero rush.',
        'Check urgent notifications right away.',
      ],
    },
    {
      'emoji': '🌤️',
      'cue': 'Slight upward nod and brighter tone even after a difficult week.',
      'answer': 'Cautiously Hopeful',
      'options': ['Defeated', 'Cautiously Hopeful', 'Indifferent'],
      'insight': 'Hope often starts quietly as small openness to tomorrow.',
      'supportQuestion': 'What encourages fragile hope warmly?',
      'supportAnswer': 'Protect small realistic expectations and rest.',
      'supportOptions': [
        'Protect small realistic expectations and rest.',
        'Ignore small progress unless everything changes.',
      ],
    },
  ];

  int get _targetRounds {
    switch (widget.difficulty) {
      case GameDifficulty.gentle:
        return 3;
      case GameDifficulty.balanced:
        return 4;
      case GameDifficulty.deepFocus:
        return _allScenarios.length;
    }
  }

  bool get _includeBonusSupport => widget.difficulty == GameDifficulty.deepFocus;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_isCompleted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _resetGame() {
    setState(() {
      _round = 0;
      _score = 0;
      _correctCount = 0;
      _elapsedSeconds = 0;
      _selectedEmotion = null;
      _feedback = null;
      _bonusStepDone = false;
      _isCompleted = false;
    });
  }

  void _pickEmotion(String choice) {
    final current = _allScenarios[_round];
    final correct = choice == current['answer'];
    setState(() {
      _selectedEmotion = choice;
      if (correct) {
        _correctCount++;
        _score += 20;
        _feedback = 'Spot on! ${current['insight']}';
      } else {
        _score += 8;
        _feedback =
            'Clue: "${current['answer']}" fits best. ${current['insight']}';
      }
      if (!_includeBonusSupport) {
        _bonusStepDone = true;
      }
    });
  }

  void _pickSupport(String choice) {
    final current = _allScenarios[_round];
    final correct = choice == current['supportAnswer'];
    setState(() {
      _bonusStepDone = true;
      if (correct) {
        _score += 10;
        _feedback = 'Warm & balanced support (+10 bonus).';
      } else {
        _feedback = 'Helpful reminder: "${current['supportAnswer']}"';
      }
    });
  }

  void _nextRound() {
    if (_round >= _targetRounds - 1) {
      setState(() => _isCompleted = true);
    } else {
      setState(() {
        _round++;
        _selectedEmotion = null;
        _feedback = null;
        _bonusStepDone = false;
      });
    }
  }

  void _finishGame() {
    final secs = max(_elapsedSeconds, 15);
    final maxScore = _targetRounds * (_includeBonusSupport ? 30 : 20);
    final metrics = GameResultMetrics(
      score: _score.clamp(20, 150),
      maxScore: maxScore,
      difficulty: widget.difficulty,
      levelReached: _targetRounds,
      highlightLabel: '$_correctCount/$_targetRounds Expressions Matched',
    );
    if (widget.onCompleteWithMetrics != null) {
      widget.onCompleteWithMetrics!(secs, metrics);
    } else {
      widget.onFinish(secs);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = _allScenarios[_round];
    final options = current['options'] as List<String>;
    final supportOptions = current['supportOptions'] as List<String>;
    final isLast = _round == _targetRounds - 1;

    if (_isCompleted) {
      final maxScore = _targetRounds * (_includeBonusSupport ? 30 : 20);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          WellnessGameHeader(
            modeLabel: 'Emotion Detective',
            elapsedSeconds: _elapsedSeconds,
            score: _score,
            progressText: '$_correctCount/$_targetRounds Matched',
            difficulty: widget.difficulty,
          ),
          const SizedBox(height: 12),
          GameCompletionBanner(
            metrics: GameResultMetrics(
              score: _score,
              maxScore: maxScore,
              difficulty: widget.difficulty,
              levelReached: _targetRounds,
              highlightLabel:
                  '$_correctCount/$_targetRounds Empathy Cues Spotted',
            ),
            elapsedSeconds: _elapsedSeconds,
            onReplay: _resetGame,
            onClaimAndFinish: _finishGame,
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WellnessGameHeader(
          modeLabel: 'Emotion Detective',
          elapsedSeconds: _elapsedSeconds,
          score: _score,
          progressText: 'Round ${_round + 1}/$_targetRounds',
          difficulty: widget.difficulty,
          onStepOut: _round >= 1 ? _finishGame : null,
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.darkDivider : AppColors.divider,
            ),
          ),
          child: Column(
            children: [
              Text(current['emoji'] as String,
                  style: const TextStyle(fontSize: 48)),
              const SizedBox(height: 8),
              Text(
                current['cue'] as String,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : const Color(0xFF24243A),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final opt in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed:
                    _selectedEmotion == null ? () => _pickEmotion(opt) : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  side: BorderSide(
                    color: _selectedEmotion == opt
                        ? AppColors.primary
                        : (isDark
                            ? AppColors.darkDivider
                            : const Color(0xFFD1D5DB)),
                    width: _selectedEmotion == opt ? 2 : 1,
                  ),
                ),
                child: Text(
                  opt,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
              ),
            ),
          ),
        if (_selectedEmotion != null && _includeBonusSupport && !_bonusStepDone) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              current['supportQuestion'] as String,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (final sOpt in supportOptions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _pickSupport(sOpt),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  child: Text(sOpt, textAlign: TextAlign.center),
                ),
              ),
            ),
        ],
        if (_feedback != null && _bonusStepDone) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _feedback!,
              style: TextStyle(
                fontSize: 12,
                color: isDark
                    ? const Color(0xFFA7F3D0)
                    : const Color(0xFF065F46),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _nextRound,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                isLast ? 'See Empathy Summary' : 'Next Expression',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
