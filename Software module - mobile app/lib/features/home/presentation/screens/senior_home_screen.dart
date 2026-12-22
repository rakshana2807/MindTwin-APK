import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../providers/app_providers.dart';

/// Dedicated Senior Citizen Dashboard (Age > 45).
/// High-contrast calm sage & warm cream palette, large readable typography,
/// voice-first Mindy support, and full access to real MindTwin providers.
class SeniorHomeScreen extends ConsumerWidget {
  const SeniorHomeScreen({super.key});

  static const Color _bgCream = Color(0xFFF6F7F4);
  static const Color _cardWhite = Color(0xFFFFFFFF);
  static const Color _sageDeep = Color(0xFF1F4E46);
  static const Color _sageAccent = Color(0xFF2E7D6B);
  static const Color _sageSoft = Color(0xFFE4F0EC);
  static const Color _textDark = Color(0xFF1A2421);
  static const Color _textMuted = Color(0xFF4B5E58);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final moods = ref.watch(moodEntriesProvider);
    final wearable = ref.watch(wearableProvider);
    final xp = ref.watch(userXpProvider);
    final lang = ref.watch(mindyChatProvider).selectedLanguage;

    final firstName = (user?.fullName.trim().isNotEmpty ?? false)
        ? user!.fullName.trim().split(' ').first
        : 'Friend';
    final latestMood = moods.isNotEmpty ? moods.first.mood : null;
    final latestReading = wearable.latestReading;

    return Scaffold(
      backgroundColor: _bgCream,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Senior Wellness Sanctuary',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: _sageAccent,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Hello, $firstName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: _textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: () {
                          ref.read(voiceServiceProvider).speakText(
                                'Hello $firstName. How are you feeling today? Tap Check In or Talk to Mindy whenever you are ready.',
                                lang,
                              );
                        },
                        style: IconButton.styleFrom(
                          backgroundColor: _sageSoft,
                          foregroundColor: _sageDeep,
                          minimumSize: const Size(52, 52),
                        ),
                        icon: const Icon(Icons.volume_up_rounded, size: 26),
                        tooltip: 'Read Welcome Aloud',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Voice-First Mindy Companion Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _sageDeep,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: _sageDeep.withOpacity(0.22),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.spa_rounded,
                                color: Colors.white, size: 26),
                            SizedBox(width: 10),
                            Text(
                              'Mindy Companion',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          latestMood != null
                              ? 'Last check-in: $latestMood. Take a calm moment whenever you like.'
                              : 'How are you feeling today? Share by voice or tap.',
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            color: Color(0xFFE2F1ED),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: ElevatedButton.icon(
                                  onPressed: () => context.push('/mood-checkin'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: _sageDeep,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: const Icon(Icons.favorite_rounded),
                                  label: const Text(
                                    'Check In',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: OutlinedButton.icon(
                                  onPressed: () => context.go('/mindy-chat'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: Colors.white70,
                                      width: 1.4,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: const Icon(Icons.mic_rounded),
                                  label: const Text(
                                    'Talk to Mindy',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Wellness Vitals Summary
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _cardWhite,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: _sageSoft, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Wellness Vitals',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: _textDark,
                              ),
                            ),
                            TextButton(
                              onPressed: () => context.go('/wearable'),
                              child: Text(
                                wearable.isConnected ? 'Connected' : 'Connect Band',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _sageAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          latestReading != null
                              ? 'Heart Rate: ${latestReading.heartRate?.toStringAsFixed(0) ?? '--'} bpm  •  SpO2: ${latestReading.spo2?.toStringAsFixed(0) ?? '--'}%'
                              : 'No wearable connected. All MindTwin check-ins and Mindy guidance work without a device.',
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: _textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Large Clear Navigation Tiles
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.25,
                    children: [
                      _SeniorTile(
                        icon: Icons.yard_rounded,
                        title: 'Digital Garden',
                        subtitle: '${xp.totalXP} XP grown',
                        onTap: () => context.go('/garden'),
                      ),
                      _SeniorTile(
                        icon: Icons.self_improvement_rounded,
                        title: 'Calm Practices',
                        subtitle: 'Meditation & journals',
                        onTap: () => context.go('/activities'),
                      ),
                      _SeniorTile(
                        icon: Icons.insights_rounded,
                        title: 'Health Insights',
                        subtitle: 'Trends & PDF report',
                        onTap: () => context.go('/insights'),
                      ),
                      _SeniorTile(
                        icon: Icons.person_rounded,
                        title: 'My Profile',
                        subtitle: 'Language & settings',
                        onTap: () => context.go('/profile'),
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

class _SeniorTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SeniorTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SeniorHomeScreen._cardWhite,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: SeniorHomeScreen._sageSoft,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 30, color: SeniorHomeScreen._sageAccent),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: SeniorHomeScreen._textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: SeniorHomeScreen._textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
