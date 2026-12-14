import 'package:flutter/material.dart';
import 'package:mificha_web/core/theme/app_colors.dart';

class AgendaDayFilterBar extends StatelessWidget {
  const AgendaDayFilterBar({
    super.key,
    required this.isCompact,
    required this.weekdayNames,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final bool isCompact;
  final Map<int, String> weekdayNames;
  final int? selectedDay;
  final ValueChanged<int?> onSelectDay;

  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);

  Widget _buildPill(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: _tealVibrant,
      backgroundColor: AppColors.surfaceWhite,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppColors.navyPrimary,
      ),
      side: BorderSide(
        color: selected ? _tealVibrant : _tealVibrant.withValues(alpha: 0.25),
      ),
      onSelected: (_) => onTap(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      const Text(
        'Filtrar día:',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: AppColors.navyPrimary,
        ),
      ),
      _buildPill('Todos los días', selectedDay == null, () => onSelectDay(null)),
      ...weekdayNames.entries.map(
        (e) => _buildPill(
          e.value,
          selectedDay == e.key,
          () => onSelectDay(e.key),
        ),
      ),
    ];

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
      ),
      child: isCompact
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: items
                    .map(
                      (w) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: w,
                      ),
                    )
                    .toList(),
              ),
            )
          : Wrap(
              spacing: 7,
              runSpacing: 7,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: items,
            ),
    );
  }
}
