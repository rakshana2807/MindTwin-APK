/// Localization helper for the MindTwin AI Child Universe
/// Supports: 'English', 'Tamil', and 'Tanglish'.
class ChildL10n {
  final String language;

  const ChildL10n(this.language);

  bool get isTamil => language.toLowerCase() == 'tamil';
  bool get isTanglish => language.toLowerCase() == 'tanglish';

  String tr(String en, {String? ta, String? tanglish}) {
    if (isTamil && ta != null && ta.isNotEmpty) return ta;
    if (isTanglish && tanglish != null && tanglish.isNotEmpty) return tanglish;
    return en;
  }

  String get navHome => tr('Home', ta: 'முகப்பு', tanglish: 'Home');
  String get navMindy => tr('Mindy', ta: 'மிண்டி', tanglish: 'Mindy');
  String get navGarden => tr('Garden', ta: 'தோட்டம்', tanglish: 'Garden');
  String get navActivities => tr('Activities', ta: 'செயல்கள்', tanglish: 'Play');
  String get navProfile => tr('Profile', ta: 'சுயவிவரம்', tanglish: 'Profile');

  String get greetingPrefix =>
      tr('Hey,', ta: 'வணக்கம்,', tanglish: 'Hey,');
  String get howAreYouFeeling => tr(
        'How are you feeling today?',
        ta: 'இன்று நீங்கள் எப்படி உணர்கிறீர்கள்?',
        tanglish: 'Inniku eppadi feel panreenga?',
      );
  String get shareMoodSubtitle => tr(
        'Share your mood to grow your magic garden!',
        ta: 'உங்கள் மாயத் தோட்டத்தை வளர்க்க மனநிலையைப் பகிரவும்!',
        tanglish: 'Unga magic garden valara mood share pannunga!',
      );
  String get letsCheckIn => tr(
        "Let's Check In",
        ta: 'சரிபார்ப்போம்',
        tanglish: 'Check In Pannalam',
      );
  String get videoMood => tr(
        'Video Mood',
        ta: 'வீடியோ பதிவு',
        tanglish: 'Video Mood',
      );
  String get pickYourMood => tr(
        'Pick Your Mood',
        ta: 'மனநிலையைத் தேர்ந்தெடு',
        tanglish: 'Unga Mood Pick Pannunga',
      );
  String get tapEmoji => tr(
        'Tap an emoji',
        ta: 'ஒரு எமோஜியைத் தட்டவும்',
        tanglish: 'Emoji tap pannunga',
      );
  String get todaysAdventure => tr(
        "Today's Adventure",
        ta: 'இன்றைய சாகசம்',
        tanglish: "Today's Adventure",
      );
  String get exploreMindTwin => tr(
        'Explore MindTwin',
        ta: 'மைண்ட்ட்வின் உலகம்',
        tanglish: 'Explore MindTwin',
      );
  String get myParents => tr(
        'My Parents',
        ta: 'என் பெற்றோர்',
        tanglish: 'En Parents',
      );
  String get badges => tr(
        'Badges',
        ta: 'பதக்கங்கள்',
        tanglish: 'Badges',
      );
  String get sensors => tr(
        'Sensors',
        ta: 'சென்சார்கள்',
        tanglish: 'Sensors',
      );
  String get notifications => tr(
        'Notifications',
        ta: 'அறிவிப்புகள்',
        tanglish: 'Notifications',
      );
  String get languageTitle => tr(
        'Language',
        ta: 'மொழி',
        tanglish: 'Language',
      );
  String get switchMode => tr(
        'Switch Dashboard Mode',
        ta: 'டாஷ்போர்டு மாற்றவும்',
        tanglish: 'Dashboard Mode Mathunga',
      );
}
