import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _handleReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .sendPasswordReset(_emailController.text.trim());
      if (mounted) {
        setState(() {
          _isLoading = false;
          _emailSent = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                child: Row(
                  children: [
                    IcyNeumorphicIconOrb(
                      icon: Icons.arrow_back_ios_new_rounded,
                      size: 42,
                      iconSize: 18,
                      onTap: () => context.pop(),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Reset Password',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: IcyNeumorphicCard(
                        borderRadius: 28,
                        padding: const EdgeInsets.all(24),
                        child: _emailSent
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.accentMint.withOpacity(0.35),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.mark_email_read_outlined,
                                      size: 52,
                                      color: Color(0xFF0D6832),
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  Text(
                                    'Check Your Email',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'We sent password reset instructions to ${_emailController.text.trim()}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.45,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  CustomButton(
                                    text: 'Back to Sign In',
                                    onPressed: () => context.pop(),
                                  ),
                                ],
                              )
                            : Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Forgot Password',
                                      style: TextStyle(
                                        fontSize: 25,
                                        fontWeight: FontWeight.w800,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Enter the email address associated with your account to receive a secure recovery link.',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.45,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    IcyNeumorphicTextField(
                                      controller: _emailController,
                                      label: AppStrings.emailHint,
                                      hint: 'name@example.com',
                                      keyboardType: TextInputType.emailAddress,
                                      prefixIcon: Icons.email_outlined,
                                      validator: Validators.validateEmail,
                                    ),
                                    const SizedBox(height: 26),
                                    CustomButton(
                                      text: 'Send Reset Link',
                                      isLoading: _isLoading,
                                      onPressed: _handleReset,
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
