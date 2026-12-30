import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../provider/app_provider.dart';
import '../theme/app_theme.dart';

Future<String?> showCityPickerSheet(
  BuildContext context, {
  String currentCity = '',
}) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: palette.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CityPickerSheet(currentCity: currentCity),
  );
}

class _CityPickerSheet extends StatefulWidget {
  final String currentCity;

  const _CityPickerSheet({required this.currentCity});

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<CityOption> _allCities = CityOption.fallbackList;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    final provider = context.read<AppProvider>();
    final cities = await provider.api.fetchCities();
    if (mounted && cities.isNotEmpty) {
      setState(() => _allCities = cities);
    }
  }

  List<CityOption> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _allCities;
    return _allCities.where((c) => c.matchesQuery(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final filtered = _filtered;
    final typed = _query.trim();
    final canonicalTyped =
        typed.length >= 2 ? CityOption.normalizeCityInput(typed, _allCities) : '';
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final compactSheet = screenHeight < 480 || textScale > 1.35;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: compactSheet ? 0.92 : 0.78,
      maxChildSize: 0.96,
      minChildSize: 0.45,
      builder: (_, scrollCtrl) => SafeArea(
        top: false,
        child: ListView(
          controller: scrollCtrl,
          cacheExtent: 800,
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            keyboardInset > 0 ? keyboardInset + 24 : 28,
          ),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: compactSheet ? 10 : 16),
            Text(
              'Choose Match Location',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compactSheet ? 18 : 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "You'll see hobby buddies & squads in your city first, then nearest cities.",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, color: palette.textSecondary),
            ),
            SizedBox(height: compactSheet ? 10 : 14),
            TextField(
              controller: _searchCtrl,
              autofocus: false,
              textCapitalization: TextCapitalization.words,
              onChanged: (val) => setState(() => _query = val),
              decoration: InputDecoration(
                hintText: 'Search city or neighborhood (e.g. Indiranagar)...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        constraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.cancel_rounded, size: 18),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            if (typed.length >= 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  button: true,
                  label: 'Use $canonicalTyped',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).pop(canonicalTyped),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: palette.brandSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.add_location_alt_rounded,
                              size: 19,
                              color: palette.brandOnSurface,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Use "$canonicalTyped"',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.brandOnSurface,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: palette.brandOnSurface,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ...List.generate(filtered.length, (idx) {
              final c = filtered[idx];
              final isCurrentCity = widget.currentCity
                  .toLowerCase()
                  .startsWith(c.city.toLowerCase());
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (idx > 0) const Divider(height: 20),
                  Semantics(
                    button: true,
                    selected: isCurrentCity,
                    label: '${c.city}, ${c.country}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(c.city),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_city_rounded,
                                size: 20,
                                color: isCurrentCity
                                    ? palette.brandOnSurface
                                    : palette.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  c.city,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: isCurrentCity
                                        ? palette.brandOnSurface
                                        : palette.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  c.country,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: palette.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (c.areas.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: c.areas.map((area) {
                        final fullLabel = '${c.city} · $area';
                        final selected = widget.currentCity.toLowerCase() ==
                            fullLabel.toLowerCase();
                        return Semantics(
                          button: true,
                          selected: selected,
                          label: '$area in ${c.city}',
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(100),
                              onTap: () => Navigator.of(context).pop(fullLabel),
                              child: Container(
                                alignment: Alignment.center,
                                width: null,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      selected ? AppColors.brand : palette.subtle,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  area,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : palette.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}
