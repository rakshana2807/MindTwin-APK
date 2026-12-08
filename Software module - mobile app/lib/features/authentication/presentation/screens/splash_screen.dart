import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.04).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final hasError = authState.hasError;
    final errObj = authState.error;
    final isNetworkIssue = errObj is AppFailure &&
        (errObj.code == 'network-unavailable' ||
            errObj.code == 'network-request-failed');
    final isConfigIssue =
        errObj is AppFailure && errObj.code == 'firebase-init-failed';
    final errorTitle = isNetworkIssue
        ? 'Connection Issue During Restore'
        : (isConfigIssue
            ? 'Firebase Initialization Failed'
            : 'Session Restoration Paused');
    final errorMsg = errObj is AppFailure
        ? errObj.message
        : (errObj?.toString() ?? 'Could not verify your session.');

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IcyNeumorphicBackdrop(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: hasError ? 1.0 : _scaleAnimation.value,
                        child: Container(
                          width: 118,
                          height: 118,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [p.cardTop, p.cardBottom],
                            ),
                            boxShadow: p.elevatedShadows,
                            border: Border.all(
                              color: hasError
                                  ? AppColors.errorRed.withOpacity(0.55)
                                  : p.rimBorder,
                              width: 2.2,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: hasError
                                    ? const LinearGradient(
                                        colors: [
                                          AppColors.warningOrange,
                                          AppColors.errorRed,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      )
                                    : LinearGradient(
                                        colors: [
                                          p.accentBlueLight,
                                          p.accentBlue,
                                          p.accentBlueDeep,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (hasError
                                            ? AppColors.errorRed
                                            : p.accentBlue)
                                        .withOpacity(0.35),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Icon(
                                hasError
                                    ? Icons.sync_problem_rounded
                                    : Icons.psychology_rounded,
                                size: 44,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 30),
                  FadeTransition(
                    opacity: _opacityAnimation,
                    child: Column(
                      children: [
                        Text(
                          AppStrings.appName,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppStrings.appTagline,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const IcyFrostBadge(
                          label: 'Multilingual AI Wellness & Monitoring',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  if (hasError)
                    IcyNeumorphicCard(
                      key: const Key('splash_session_error_card'),
                      borderRadius: 22,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          Text(
                            errorTitle,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            errorMsg,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('splash_sign_in_btn'),
                                  onPressed: () {
                                    ref
                                        .read(authStateProvider.notifier)
                                        .acknowledgeErrorToSignIn();
                                  },
                                  child: const Text('Sign In'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  key: const Key('splash_retry_btn'),
                                  onPressed: () {
                                    ref
                                        .read(authStateProvider.notifier)
                                        .retryRestore();
                                  },
                                  child: const Text('Retry'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else ...[
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.8,
                        valueColor: AlwaysStoppedAnimation<Color>(p.accentBlue),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Restoring your authenticated session...',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: p.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
