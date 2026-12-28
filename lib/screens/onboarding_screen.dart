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
  late TextEditingController _cityCtrl;
  late TextEditingController _bioCtrl;
  String _skillLevel = 'Casual / Just for Fun';
  final Set<String> _selectedAvailability = {'Weekday Evenings (5–9 PM)'};
  String _avatarColor = '#FF6B4A';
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
    final user = context.read<AppProvider>().currentUser;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _cityCtrl = TextEditingController(
      text: (user?.city.isNotEmpty == true) ? user!.city : 'Bengaluru',
    );
    _bioCtrl = TextEditingController(text: user?.bio ?? '');
    if (user != null) {
      _selectedHobbies.addAll(user.hobbies);
      _skillLevel = user.skillLevel;
      if (user.availability.isNotEmpty) {
        _selectedAvailability
          ..clear()
          ..addAll(user.availability);
      }
      if (AppColors.avatarPaletteHex.contains(user.avatarColor)) {
        _avatarColor = user.avatarColor;
      }
      _photos = [...user.photos];
    }
  }

  @override
  void dispose() {
    _customHobbyCtrl.dispose();
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _addCustomHobby() {
    final raw = _customHobbyCtrl.text.trim();
    if (raw.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _selectedHobbies.add(raw);
      _customHobbyCtrl.clear();
    });
  }

  Future<void> _saveInterestsOnly() async {
    if (_selectedHobbies.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one activity to save.'),
        ),
      );
      return;
    }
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
    if (_selectedHobbies.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one activity to continue.'),
        ),
      );
      return;
    }
    final provider = context.read<AppProvider>();
    try {
      await provider.updateMyProfile({
        'name': _nameCtrl.text.trim().isEmpty
            ? 'Member'
            : _nameCtrl.text.trim(),
        'city': _cityCtrl.text.trim().isEmpty
            ? 'Nearby'
            : _cityCtrl.text.trim(),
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
      appBarTitle = _step == 0 ? 'Interests' : 'About You';
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text(
          appBarTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_isFullOnboarding && _step == 1)
            TextButton(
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
                backgroundColor: AppColors.surfaceSubtle,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.brand),
              )
            else
              Container(height: 1, color: AppColors.hairline),

            Expanded(
              child: (_isInterestsOnly || (_isFullOnboarding && _step == 0))
                  ? _buildStepOneHobbies(catalog, customHobbies)
                  : _buildStepTwoVibe(
                      catalog,
                      showCityField: _isFullOnboarding,
                    ),
            ),

            // Clean Bottom Action Bar
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.hairline)),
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
                  : Row(
                      children: [
                        Text(
                          '${_selectedHobbies.length} selected',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: provider.busy
                              ? null
                              : () {
                                  if (_isInterestsOnly) {
                                    _saveInterestsOnly();
                                    return;
                                  }
                                  if (_step == 0) {
                                    if (_selectedHobbies.isEmpty) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Choose at least 1 hobby or sport.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    setState(() => _step = 1);
                                  } else {
                                    _finishFullOnboarding();
                                  }
                                },
                          child: Text(
                            _isInterestsOnly
                                ? 'Save Interests'
                                : (_step == 0
                                    ? 'Continue'
                                    : 'Start Exploring'),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepOneHobbies(
    HobbyCatalog catalog,
    List<String> customHobbies,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        const Text(
          'What do you enjoy after 5 PM?',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          "Pick sports and activities you'd love to do with others, or add your own.",
          style: TextStyle(
            fontSize: 14.5,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customHobbyCtrl,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _addCustomHobby(),
                decoration: const InputDecoration(
                  hintText: 'Add custom activity (e.g. Frisbee, Running)...',
                  prefixIcon: Icon(Icons.add_rounded),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: _addCustomHobby,
              child: const Text('Add'),
            ),
          ],
        ),

        if (customHobbies.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: customHobbies
                .map(
                  (h) => HobbyPill(
                    label: h,
                    isSelected: true,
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 9,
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
    HobbyCatalog catalog, {
    required bool showCityField,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Row(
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
                  const Text(
                    'Card Accent Color',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: AppColors.avatarPaletteHex.map((hex) {
                      final active = _avatarColor == hex;
                      final c = AppColors.fromHex(hex);
                      return GestureDetector(
                        onTap: () => setState(() => _avatarColor = hex),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: active
                                ? Border.all(
                                    color: AppColors.textPrimary,
                                    width: 2.5,
                                  )
                                : null,
                          ),
                          child: active
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 15,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),
        PhotoPickerStrip(
          photos: _photos,
          onChanged: (next) => setState(() => _photos = next),
        ),
        const SizedBox(height: 22),

        const Text(
          'Display Name',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _nameCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Your name'),
        ),

        if (showCityField) ...[
          const SizedBox(height: 16),
          const Text(
            'City & Neighborhood',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _cityCtrl,
            decoration: InputDecoration(
              hintText: 'e.g. Bengaluru · Indiranagar',
              suffixIcon: TextButton.icon(
                onPressed: () async {
                  final picked = await showCityPickerSheet(
                    context,
                    currentCity: _cityCtrl.text,
                  );
                  if (picked != null && picked.trim().isNotEmpty && mounted) {
                    setState(() => _cityCtrl.text = picked.trim());
                  }
                },
                icon: const Icon(Icons.public_rounded, size: 16),
                label: const Text('Browse'),
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),
        const Text(
          'Bio (Optional)',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _bioCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText:
                'A short bio about the sports, walks, or hobbies you enjoy...',
          ),
        ),

        const SizedBox(height: 20),
        const Text(
          'Experience Level',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: catalog.skillLevels.map((lvl) {
            final active = _skillLevel == lvl;
            return ChoiceChip(
              label: Text(lvl),
              selected: active,
              showCheckmark: false,
              selectedColor: AppColors.textPrimary,
              backgroundColor: AppColors.surfaceSubtle,
              side: BorderSide.none,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? Colors.white : AppColors.textPrimary,
              ),
              onSelected: (_) => setState(() => _skillLevel = lvl),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),
        const Text(
          'Availability',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: catalog.availabilitySlots.map((slot) {
            final active = _selectedAvailability.contains(slot);
            return FilterChip(
              label: Text(slot),
              selected: active,
              showCheckmark: false,
              selectedColor: AppColors.brandSoft,
              backgroundColor: AppColors.surfaceSubtle,
              side: active
                  ? BorderSide(color: AppColors.brand.withValues(alpha: 0.4))
                  : BorderSide.none,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.brand : AppColors.textPrimary,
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
            );
          }).toList(),
        ),
      ],
    );
  }
}
