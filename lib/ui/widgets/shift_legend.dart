import 'package:material_ui/material_ui.dart';

import '../../models/shift_kind.dart';
import '../../theme/app_theme.dart';

/// Colour key so the calendar never relies on colour alone.
class ShiftLegend extends StatelessWidget {
  const ShiftLegend({super.key});

  static const List<ShiftKind> _kinds = [
    ShiftKind.work,
    ShiftKind.dayOff,
    ShiftKind.standby,
    ShiftKind.training,
  ];

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: ShiftPalette.mutedForeground);

    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final kind in _kinds)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: ShiftPalette.background(kind),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: ShiftPalette.border),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                kind == ShiftKind.training ? 'Training (TRN)' : kind.label,
                style: style,
              ),
            ],
          ),
      ],
    );
  }
}
