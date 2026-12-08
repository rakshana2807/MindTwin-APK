import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../providers/app_providers.dart';
import '../../../digital_twin/presentation/widgets/twin_avatar_portrait.dart';
import '../../../gamification/domain/gamification_models.dart';
import '../../domain/user_model.dart';

/// One-time completion step for Version 1 accounts that do not yet have
/// Date of Birth or Gender saved. Preserves all existing XP, mood history,
/// activities, and Digital Garden progress without fabricating profile values.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  DateTime? _selectedDob;
  UserGender? _selectedGender;
  String? _dobError;
  String? _genderError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _selectedDob = user?.dateOfBirth;
    _selectedGender = user?.gender;
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = _selectedDob ??
        DateTime(now.year - 21, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Select Date of Birth',
    );
    if (picked != null) {
      setState(() {
        _selectedDob = DateTime(picked.year, picked.month, picked.day);
        _dobError = Validators.validateDateOfBirth(_selectedDob);
      });
    }
  }

  Future<void> _handleComplete() async {
    final existingUser = ref.read(currentUserProvider);
    if (existingUser == null) return;

    final dobErr = Validators.validateDateOfBirth(_selectedDob);
    final gender = existingUser.gender ?? _selectedGender;
    final genderErr = gender == null ? 'Please select Female or Male' : null;

    setState(() {
      _dobError = dobErr;
      _genderError = genderErr;
    });

    if (dobErr != null || genderErr != null || _selectedDob == null || gender == null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(authStateProvider.notifier).completeLegacyProfile(
            dateOfBirth: _selectedDob!,
            gender: gender,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final calculatedAge =
        _selectedDob != null ? UserModel.calculateAge(_selectedDob!) : null;
    final lockedGender = user?.gender;
    final effectiveGender = lockedGender ?? _selectedGender;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: IcyNeumorphicCard(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TwinAvatarPortrait(
                          appearance: effectiveGender == UserGender.female
                              ? CharacterAppearancePreference.female
                              : (effectiveGender == UserGender.male
                                  ? CharacterAppearancePreference.male
                                  : CharacterAppearancePreference.neutral),
                          size: 56,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'ONE-TIME PERSONALIZATION',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.1,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Welcome back${user != null && user.fullName.isNotEmpty ? ', ${user.fullName.split(' ').first}' : ''}',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.verified_user_rounded,
                              size: 18, color: Color(0xFF059669)),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'All existing XP, mood history, activities, and Digital Garden plants remain completely intact.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF065F46),
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Date of Birth',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickDob,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _dobError != null
                                ? AppColors.errorRed
                                : (isDark
                                    ? AppColors.darkDivider
                                    : AppColors.divider),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.cake_outlined,
                                color: AppColors.primary, size: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _selectedDob != null
                                    ? DateFormat('dd MMM yyyy')
                                        .format(_selectedDob!)
                                    : 'Tap to choose date of birth',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: _selectedDob != null
                                      ? (isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.textPrimary)
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                            if (calculatedAge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Age $calculatedAge',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (_dobError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _dobError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.errorRed,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      'Select Digital Twin Profile Gender',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Creates your personalized Digital Twin avatar. This choice is permanent after saving.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _GenderChoiceCard(
                            gender: UserGender.female,
                            isSelected: effectiveGender == UserGender.female,
                            isLocked: lockedGender != null,
                            onTap: lockedGender != null
                                ? null
                                : () => setState(() {
                                      _selectedGender = UserGender.female;
                                      _genderError = null;
                                    }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _GenderChoiceCard(
                            gender: UserGender.male,
                            isSelected: effectiveGender == UserGender.male,
                            isLocked: lockedGender != null,
                            onTap: lockedGender != null
                                ? null
                                : () => setState(() {
                                      _selectedGender = UserGender.male;
                                      _genderError = null;
                                    }),
                          ),
                        ),
                      ],
                    ),
                    if (_genderError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _genderError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.errorRed,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    CustomButton(
                      text: 'Save & Continue to MindTwin',
                      isLoading: _isSaving,
                      onPressed: _handleComplete,
                    ),
                  ],
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GenderChoiceCard extends StatelessWidget {
  final UserGender gender;
  final bool isSelected;
  final bool isLocked;
  final VoidCallback? onTap;

  const _GenderChoiceCard({
    required this.gender,
    required this.isSelected,
    this.isLocked = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appearance = gender == UserGender.female
        ? CharacterAppearancePreference.female
        : CharacterAppearancePreference.male;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.12)
              : (isDark ? AppColors.darkSurface : const Color(0xFFF9FAFB)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkDivider : const Color(0xFFE5E7EB)),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            TwinAvatarPortrait(
              appearance: appearance,
              size: 48,
            ),
            const SizedBox(height: 8),
            Text(
              gender.label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              gender.twinLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
            if (isLocked && isSelected) ...[
              const SizedBox(height: 4),
              const Text(
                'Saved',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
