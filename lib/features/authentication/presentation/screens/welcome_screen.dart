import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Soft 3D Emblem Orb
                    Container(
                      width: 176,
                      height: 176,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [p.cardTop, p.cardBottom],
                        ),
                        border: Border.all(color: p.rimBorder, width: 1.5),
                        boxShadow: p.elevatedShadows,
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  p.accentBlueLight,
                                  p.accentBlue,
                                  p.accentBlueDeep,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: p.accentBlue.withOpacity(0.36),
                                  blurRadius: 22,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.psychology_rounded,
                              size: 58,
                              color: Colors.white,
                            ),
                          ),
                          Positioned(
                            top: 22,
                            right: 22,
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD1FAE5),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                                boxShadow: p.softOrbShadows,
                              ),
                              child: const Icon(
                                Icons.auto_awesome,
                                size: 17,
                                color: Color(0xFF065F46),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    IcyNeumorphicCard(
                      borderRadius: 28,
                      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                      child: Column(
                        children: [
                          Text(
                            AppStrings.appName,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Adaptive Digital Twin-Based Personalized Mental Healthcare Platform.\nMultilingual AI wellness assistance and continuous physiological monitoring.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.5,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 28),
                          CustomButton(
                            text: AppStrings.getStarted,
                            onPressed: () => context.push('/register'),
                          ),
                          const SizedBox(height: 12),
                          CustomButton(
                            text: AppStrings.login,
                            isOutlined: true,
                            onPressed: () => context.push('/login'),
                          ),
                          const SizedBox(height: 14),
                          TextButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(authStateProvider.notifier)
                                  .loginDemo();
                              if (context.mounted) {
                                context.go('/home');
                              }
                            },
                            icon: Icon(
                              Icons.flash_on_rounded,
                              size: 18,
                              color: p.accentBlue,
                            ),
                            label: Text(
                              'Instant Demo Access (Alex Vance)',
                              style: TextStyle(
                                color: p.accentBlue,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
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
          ),
        ),
      ),
    );
  }
}
