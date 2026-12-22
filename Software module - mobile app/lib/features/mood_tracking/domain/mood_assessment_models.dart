enum AssessmentAnswerType {
  emotion3d,
  emoji,
  visualCards,
  swipeCards,
  intensitySlider,
  activityIllustration,
  yesNoNotSure,
  textInput,
  voice,
  timeline,
  emotionWheel;

  static AssessmentAnswerType fromRaw(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'emotion_orb':
      case '3d_emotion':
      case 'emotion3d':
      case 'interactive_3d':
      case '3d':
        return AssessmentAnswerType.emotion3d;
      case 'emoji':
      case 'emoji_selection':
        return AssessmentAnswerType.emoji;
      case 'visual_scene_selection':
      case 'visual_scene':
      case 'visual_cards':
      case 'visualcards':
        return AssessmentAnswerType.visualCards;
      case 'swipe_cards':
      case 'swipecards':
        return AssessmentAnswerType.swipeCards;
      case 'intensity_dial':
      case 'intensity_slider':
      case 'intensityslider':
      case 'slider':
        return AssessmentAnswerType.intensitySlider;
      case 'activity_selection':
      case 'activity_illustration':
      case 'activity_illustrations':
      case 'activityillustration':
        return AssessmentAnswerType.activityIllustration;
      case 'quick_choice':
      case 'yes_no_not_sure':
      case 'yes_no':
      case 'yesnonotsure':
        return AssessmentAnswerType.yesNoNotSure;
      case 'text_response':
      case 'text_input':
      case 'text':
      case 'optional_text':
        return AssessmentAnswerType.textInput;
      case 'voice_response':
      case 'voice':
      case 'voice_input':
      case 'speech':
        return AssessmentAnswerType.voice;
      case 'interactive_timeline':
      case 'timeline':
        return AssessmentAnswerType.timeline;
      case 'emotion_wheel':
      case 'emotionwheel':
        return AssessmentAnswerType.emotionWheel;
      default:
        return AssessmentAnswerType.textInput;
    }
  }

  String get wireValue {
    switch (this) {
      case AssessmentAnswerType.emotion3d:
        return 'EMOTION_ORB';
      case AssessmentAnswerType.emoji:
        return 'EMOTION_ORB';
      case AssessmentAnswerType.visualCards:
        return 'VISUAL_SCENE_SELECTION';
      case AssessmentAnswerType.swipeCards:
        return 'SWIPE_CARDS';
      case AssessmentAnswerType.intensitySlider:
        return 'INTENSITY_DIAL';
      case AssessmentAnswerType.activityIllustration:
        return 'ACTIVITY_SELECTION';
      case AssessmentAnswerType.yesNoNotSure:
        return 'QUICK_CHOICE';
      case AssessmentAnswerType.textInput:
        return 'TEXT_RESPONSE';
      case AssessmentAnswerType.voice:
        return 'VOICE_RESPONSE';
      case AssessmentAnswerType.timeline:
        return 'INTERACTIVE_TIMELINE';
      case AssessmentAnswerType.emotionWheel:
        return 'EMOTION_WHEEL';
    }
  }
}

class InitialEmotionOption {
  final String label;
  final String emoji;
  final int colorHex;

  const InitialEmotionOption({
    required this.label,
    required this.emoji,
    required this.colorHex,
  });
}

const List<InitialEmotionOption> initialEmotionOptions = [
  InitialEmotionOption(label: 'Happy', emoji: '😊', colorHex: 0xFFF59E0B),
  InitialEmotionOption(label: 'Sad', emoji: '😔', colorHex: 0xFF3B82F6),
  InitialEmotionOption(label: 'Anxious', emoji: '😟', colorHex: 0xFF8B5CF6),
  InitialEmotionOption(label: 'Angry', emoji: '😠', colorHex: 0xFFEF4444),
  InitialEmotionOption(label: 'Calm', emoji: '😌', colorHex: 0xFF10B981),
  InitialEmotionOption(label: 'Tired', emoji: '😴', colorHex: 0xFF64748B),
  InitialEmotionOption(label: 'Confused', emoji: '😕', colorHex: 0xFFEC4899),
  InitialEmotionOption(label: 'Excited', emoji: '🤩', colorHex: 0xFFF97316),
  InitialEmotionOption(label: 'Not sure', emoji: '💭', colorHex: 0xFF0EA5E9),
];

class AssessmentTurn {
  final String question;
  final String answer;
  final AssessmentAnswerType answerType;
  final String category;
  final bool skipped;

  const AssessmentTurn({
    required this.question,
    required this.answer,
    required this.answerType,
    required this.category,
    this.skipped = false,
  });

  Map<String, dynamic> toMap() => {
        'question': question,
        'answer': answer,
        'answerType': answerType.wireValue,
        'category': category,
        'skipped': skipped,
      };
}

class AdaptiveQuestion {
  final String question;
  final AssessmentAnswerType answerType;
  final List<String> options;
  final String category;
  final String nextQuestionContext;
  final bool allowVoice;
  final bool allowSkip;
  final bool isFallback;

  const AdaptiveQuestion({
    required this.question,
    required this.answerType,
    required this.options,
    required this.category,
    required this.nextQuestionContext,
    this.allowVoice = true,
    this.allowSkip = true,
    this.isFallback = false,
  });
}

class AssessmentReflection {
  final String initialMood;
  final String primaryMood;
  final String? secondaryMood;
  final List<String> identifiedEmotions;
  final List<String> mainExperiences;
  final String emotionalSummary;
  final String mindyReflection;
  final List<String> observations;
  final List<String> suggestions;
  final String? recommendedActivityId;
  final String? recommendedActivityTitle;
  final int suggestedStressLevel;
  final bool isFallback;

  const AssessmentReflection({
    required this.initialMood,
    required this.primaryMood,
    this.secondaryMood,
    required this.identifiedEmotions,
    required this.mainExperiences,
    required this.emotionalSummary,
    required this.mindyReflection,
    required this.observations,
    required this.suggestions,
    this.recommendedActivityId,
    this.recommendedActivityTitle,
    this.suggestedStressLevel = 4,
    this.isFallback = false,
  });
}

class AdaptiveAssessmentStep {
  final bool isComplete;
  final AdaptiveQuestion? nextQuestion;
  final AssessmentReflection? reflection;

  const AdaptiveAssessmentStep.question(AdaptiveQuestion question)
      : isComplete = false,
        nextQuestion = question,
        reflection = null;

  const AdaptiveAssessmentStep.complete(AssessmentReflection this.reflection)
      : isComplete = true,
        nextQuestion = null;
}
