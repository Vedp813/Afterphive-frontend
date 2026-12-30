import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../component/city_picker_sheet.dart';
import '../component/fun_widgets.dart';
import '../component/photo_picker_strip.dart';
import '../models/models.dart';
import '../provider/app_provider.dart';
import '../service/api_service.dart';
import '../theme/app_theme.dart';

enum OnboardingEditSection {
  fullOnboarding,
  interestsOnly,
  profileOnly,
}

class OnboardingScreen extends StatefulWidget {
  final OnboardingEditSection mode;

  const OnboardingScreen({
    super.key,
    this.mode = OnboardingEditSection.fullOnboarding,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  final Set<String> _selectedHobbies = {};
  final _customHobbyCtrl = TextEditingController();
  late TextEditingController _nameCtrl;
  late TextEditingController _bioCtrl;
  String _selectedCity = 'Bengaluru';
  String _skillLevel = 'Casual / Just for Fun';
  final Set<String> _selectedAvailability = {'Weekday Evenings (5–9 PM)'};
  String _avatarColor = AppColors.avatarPaletteHex.first;
  List<String> _photos = [];

  bool get _isFullOnboarding =>
      widget.mode == OnboardingEditSection.fullOnboarding;
  bool get _isInterestsOnly =>
      widget.mode == OnboardingEditSection.interestsOnly;
  bool get _isProfileOnly => widget.mode == OnboardingEditSection.profileOnly;

  @override
  void initState() {
    super.initState();
    if (_isProfileOnly) {
      _step = 1;
    }
    final provider = context.read<AppProvider>();
    final catalog = provider.catalog;
    final user = provider.currentUser;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _selectedCity =
        (user?.city.isNotEmpty == true) ? user!.city : 'Bengaluru';
    _bioCtrl = TextEditingController(text: user?.bio ?? '');
    if (user != null) {
      for (final h in user.hobbies) {
        final norm = catalog.normalizeHobby(h);
        if (norm.isNotEmpty) {
          _selectedHobbies.add(norm);
        }
      }
      _skillLevel = user.skillLevel;
      if (user.availability.isNotEmpty) {
        _selectedAvailability
          ..clear()
          ..addAll(user.availability);
      }
      if (AppColors.avatarPaletteHex.any(
        (hex) => hex.toLowerCase() == user.avatarColor.toLowerCase(),
      )) {
        _avatarColor = AppColors.avatarPaletteHex.firstWhere(
          (hex) => hex.toLowerCase() == user.avatarColor.toLowerCase(),
        );
      }
      _photos = [...user.photos];
    }
  }

  @override
  void dispose() {
    _customHobbyCtrl.dispose();
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _addCustomHobby(HobbyCatalog catalog) {
    final norm = catalog.normalizeHobby(_customHobbyCtrl.text);
    if (norm.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      final dupe = _selectedHobbies
          .where((s) => s.toLowerCase() == norm.toLowerCase())
          .toList();
      _selectedHobbies.removeAll(dupe);
      _selectedHobbies.add(norm);
      _customHobbyCtrl.clear();
    });
  }

  Future<void> _saveInterestsOnly() async {
    if (_selectedHobbies.isEmpty) return;
    final provider = context.read<AppProvider>();
    try {
      await provider.updateMyProfile({
        'hobbies': _selectedHobbies.toList(),
        'onboarding_completed': true,
      });
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _saveProfileOnly() async {
    final provider = context.read<AppProvider>();
    try {
      await provider.updateMyProfile({
        'name': _nameCtrl.text.trim().isEmpty
            ? 'Member'
            : _nameCtrl.text.trim(),
        'city': _selectedCity,
        'bio': _bioCtrl.text.trim(),
        'photos': _photos,
        'skill_level': _skillLevel,
        'availability': _selectedAvailability.isEmpty
            ? ['Weekday Evenings (5–9 PM)']
            : _selectedAvailability.toList(),
        'avatar_color': _avatarColor,
      });
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _finishFullOnboarding() async {
    if (_selectedHobbies.isEmpty) return;
    final provider = context.read<AppProvider>();
    try {
      await provider.updateMyProfile({
        'name': _nameCtrl.text.trim().isEmpty
            ? 'Member'
            : _nameCtrl.text.trim(),
        'city': _selectedCity,
        'bio': _bioCtrl.text.trim(),
        'hobbies': _selectedHobbies.toList(),
        'photos': _photos,
        'skill_level': _skillLevel,
        'availability': _selectedAvailability.isEmpty
            ? ['Weekday Evenings (5–9 PM)']
            : _selectedAvailability.toList(),
        'avatar_color': _avatarColor,
        'onboarding_completed': true,
      });
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);
    final catalog = provider.catalog;
    final allCatalogNames = {
      for (final c in catalog.categories)
        for (final i in c.items) i.name.toLowerCase(),
    };
    final customHobbies = _selectedHobbies
        .where((h) => !allCatalogNames.contains(h.toLowerCase()))
        .toList();

    final String appBarTitle;
    if (_isInterestsOnly) {
      appBarTitle = 'Edit Interests';
    } else if (_isProfileOnly) {
      appBarTitle = 'Edit Profile';
    } else {
      appBarTitle = _step == 0 ? 'Step 1 of 2 · Interests' : 'Step 2 of 2 · About You';
    }

    final bool canProceedHobbies =
        _selectedHobbies.isNotEmpty && !provider.busy;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return PopScope(
      canPop: !(_isFullOnboarding && _step == 1),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullOnboarding && _step == 1) {
          setState(() => _step = 0);
        }
      },
      child: Scaffold(
        backgroundColor: palette.card,
        appBar: AppBar(
          backgroundColor: palette.card,
          title: Text(
            appBarTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_isFullOnboarding && _step == 0)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(64, 48),
                ),
                onPressed: provider.busy ? null : provider.logout,
                child: Text(
                  'Sign Out',
                  style: TextStyle(color: palette.textSecondary),
                ),
              ),
            if (_isFullOnboarding && _step == 1)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(64, 48),
                ),
                onPressed: () => setState(() => _step = 0),
                child: const Text('Back'),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_isFullOnboarding)
                LinearProgressIndicator(
                  value: _step == 0 ? 0.5 : 1.0,
                  minHeight: 3,
                  backgroundColor: palette.subtle,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.brand),
                )
              else
                Container(height: 1, color: palette.hairline),

              Expanded(
                child: (_isInterestsOnly || (_isFullOnboarding && _step == 0))
                    ? _buildStepOneHobbies(catalog, customHobbies, palette)
                    : _buildStepTwoVibe(
                        catalog,
                        palette,
                        showCityField: _isFullOnboarding || _isProfileOnly,
                      ),
              ),

              // Bottom Action Bar (1.0x–2.0x font-scale & 320px width proof)
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: BoxDecoration(
                  color: palette.card,
                  border: Border(top: BorderSide(color: palette.hairline)),
                ),
                child: _isProfileOnly
                    ? SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: provider.busy ? null : _saveProfileOnly,
                          child: Text(
                            provider.busy ? 'Saving...' : 'Save Profile',
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final statusLabel = (_isFullOnboarding && _step == 1)
                              ? 'Step 2 of 2 · Matching in ${_selectedCity.split('·').first.trim()}'
                              : '${_selectedHobbies.length} selected';
                          final ctaBtn = ElevatedButton(
                            onPressed: !canProceedHobbies
                                ? null
                                : () {
                                    if (_isInterestsOnly) {
                                      _saveInterestsOnly();
                                      return;
                                    }
                                    if (_step == 0) {
                                      setState(() => _step = 1);
                                    } else {
                                      _finishFullOnboarding();
                                    }
                                  },
                            child: Text(
                              _isInterestsOnly
                                  ? 'Save Interests'
                                  : (_step == 0 ? 'Continue' : 'Start Exploring'),
                              textAlign: TextAlign.center,
                            ),
                          );

                          if (textScale > 1.25 || constraints.maxWidth < 340) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  statusLabel,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ctaBtn,
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(
                                child: Text(
                                  statusLabel,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ctaBtn,
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepOneHobbies(
    HobbyCatalog catalog,
    List<String> customHobbies,
    AppPalette palette,
  ) {
    final rawLen = _customHobbyCtrl.text.length;
    final hasNonEmptyCustom = _customHobbyCtrl.text.trim().isNotEmpty;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Text(
          'What do you enjoy after 5 PM?',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "Pick sports and activities you'd love to play locally, or add your own.",
          style: TextStyle(
            fontSize: 14.5,
            height: 1.4,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 18),

        LayoutBuilder(
          builder: (context, constraints) {
            final customField = TextField(
              controller: _customHobbyCtrl,
              maxLength: HobbyCatalog.maxCustomHobbyLength,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _addCustomHobby(catalog),
              decoration: InputDecoration(
                hintText: 'Add custom activity (e.g. Frisbee)...',
                prefixIcon: const Icon(Icons.add_rounded),
                counterText: '$rawLen / ${HobbyCatalog.maxCustomHobbyLength}',
              ),
            );
            final addBtn = OutlinedButton(
              onPressed:
                  !hasNonEmptyCustom ? null : () => _addCustomHobby(catalog),
              child: const Text('Add'),
            );
            if (textScale > 1.35 || constraints.maxWidth < 340) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  customField,
                  const SizedBox(height: 8),
                  addBtn,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: customField),
                const SizedBox(width: 10),
                addBtn,
              ],
            );
          },
        ),

        if (customHobbies.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: customHobbies
                .map(
                  (h) => HobbyPill(
                    label: h,
                    isSelected: true,
                    showRemoveIcon: true,
                    onTap: () => setState(() => _selectedHobbies.remove(h)),
                  ),
                )
                .toList(),
          ),
        ],

        const SizedBox(height: 22),

        ...catalog.categories.map(
          (cat) => Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cat.category,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: cat.items.map((item) {
                    final isSelected = _selectedHobbies.any(
                      (s) => s.toLowerCase() == item.name.toLowerCase(),
                    );
                    return HobbyPill(
                      label: item.name,
                      isSelected: isSelected,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          final existing = _selectedHobbies
                              .where(
                                (s) =>
                                    s.toLowerCase() == item.name.toLowerCase(),
                              )
                              .toList();
                          if (existing.isNotEmpty) {
                            _selectedHobbies.removeAll(existing);
                          } else {
                            _selectedHobbies.add(item.name);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepTwoVibe(
    HobbyCatalog catalog,
    AppPalette palette, {
    required bool showCityField,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UserAvatar(
              name: _nameCtrl.text.isEmpty ? 'You' : _nameCtrl.text,
              seed: _nameCtrl.text,
              preferredHex: _avatarColor,
              photoUrl: _photos.isNotEmpty ? _photos.first : null,
              size: 64,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Card Accent Color',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: List.generate(
                      AppColors.avatarPaletteHex.length,
                      (idx) {
                        final hex = AppColors.avatarPaletteHex[idx];
                        final colorName = AppColors.avatarPaletteNames[idx];
                        final active =
                            _avatarColor.toLowerCase() == hex.toLowerCase();
                        final c = AppColors.fromHex(hex);
                        return Semantics(
                          button: true,
                          selected: active,
                          label: 'Accent color $colorName',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _avatarColor = hex),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: active
                                        ? Border.all(
                                            color: palette.textPrimary,
                                            width: 2.5,
                                          )
                                        : null,
                                  ),
                                  child: active
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),
        PhotoPickerStrip(
          photos: _photos,
          onChanged: (next) => setState(() => _photos = next),
        ),
        const SizedBox(height: 22),

        Text(
          'Display Name',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Your name'),
        ),

        if (showCityField) ...[
          const SizedBox(height: 16),
          Text(
            'City & Neighborhood',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            button: true,
            excludeSemantics: true,
            label: 'Match location $_selectedCity. Tap to browse cities',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final picked = await showCityPickerSheet(
                  context,
                  currentCity: _selectedCity,
                );
                if (picked != null && picked.trim().isNotEmpty && mounted) {
                  setState(() => _selectedCity = picked.trim());
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: palette.subtle,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        color: palette.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedCity,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        'Browse',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.brandOnSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),
        Text(
          'Bio (Recommended — boosts match quality!)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _bioCtrl,
          maxLines: 3,
          maxLength: 280,
          decoration: const InputDecoration(
            hintText:
                'What do you play after 5 PM? (e.g. Intermediate badminton doubles in Indiranagar or easy 5K sunset walks!)',
          ),
        ),

        const SizedBox(height: 16),
        Text(
          'Experience Level',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: catalog.skillLevels.map((lvl) {
            final active = _skillLevel == lvl;
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: ChoiceChip(
                label: Text(lvl),
                selected: active,
                showCheckmark: false,
                selectedColor: AppColors.brand,
                backgroundColor: palette.subtle,
                side: BorderSide.none,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? Colors.white : palette.textPrimary,
                ),
                onSelected: (_) => setState(() => _skillLevel = lvl),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),
        Text(
          'Availability',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: catalog.availabilitySlots.map((slot) {
            final active = _selectedAvailability.contains(slot);
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: FilterChip(
                label: Text(slot),
                selected: active,
                showCheckmark: false,
                selectedColor: palette.brandSoft,
                backgroundColor: palette.subtle,
                side: active
                    ? BorderSide(color: AppColors.brand.withValues(alpha: 0.45))
                    : BorderSide.none,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? palette.brandOnSurface : palette.textPrimary,
                ),
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedAvailability.add(slot);
                    } else {
                      _selectedAvailability.remove(slot);
                    }
                  });
                },
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
