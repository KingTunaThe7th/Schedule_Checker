import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/shuttle_schedule.dart';
import '../../state/shuttle_alarm_controller.dart';
import '../../theme/app_theme.dart';

/// Company shuttle timetable with per-departure alarms on the PNH → KTI side.
class BusTimesView extends StatefulWidget {
  const BusTimesView({super.key, required this.controller});

  final ShuttleAlarmController controller;

  @override
  State<BusTimesView> createState() => _BusTimesViewState();
}

class _BusTimesViewState extends State<BusTimesView> {
  ShuttleRoute _route = ShuttleRoute.pnhToKti;

  Future<void> _toggleAlarm(ShuttleTrip trip, bool enabled) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await widget.controller.setAlarm(trip, enabled);
    if (!mounted || error == null) return;
    messenger.showSnackBar(
      SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final trips = shuttleTripsFor(_route);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            const _ScheduleHeaderCard(),
            const SizedBox(height: 14),
            SegmentedButton<ShuttleRoute>(
              showSelectedIcon: false,
              segments: [
                for (final route in ShuttleRoute.values)
                  ButtonSegment<ShuttleRoute>(
                    value: route,
                    label: Text(route.label),
                  ),
              ],
              selected: {_route},
              onSelectionChanged: (selection) =>
                  setState(() => _route = selection.first),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ShiftPalette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _RouteHeader(
                    route: _route,
                    tripCount: trips.length,
                    activeAlarmCount: widget.controller.activeAlarmCount,
                  ),
                  const Divider(height: 1),
                  for (var i = 0; i < trips.length; i++) ...[
                    _TripRow(
                      trip: trips[i],
                      controller: widget.controller,
                      onToggleAlarm: (enabled) =>
                          unawaited(_toggleAlarm(trips[i], enabled)),
                    ),
                    if (i != trips.length - 1)
                      const Divider(height: 1, indent: 14, endIndent: 14),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScheduleHeaderCard extends StatelessWidget {
  const _ScheduleHeaderCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ShiftPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.directions_bus_outlined,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Company shuttle schedule',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Updated $shuttleScheduleUpdatedLabel · Phnom Penh time',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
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
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.alarm_on_outlined, size: 20, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Alarms are available on the PNH → KTI side only. Each '
                    'switch rings once, 2 hours before departure.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteHeader extends StatelessWidget {
  const _RouteHeader({
    required this.route,
    required this.tripCount,
    required this.activeAlarmCount,
  });

  final ShuttleRoute route;
  final int tripCount;
  final int activeAlarmCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route.label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${route.pdfLabel} · $tripCount trips',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (route.supportsAlarm && activeAlarmCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$activeAlarmCount alarm${activeAlarmCount == 1 ? '' : 's'} set',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({
    required this.trip,
    required this.controller,
    required this.onToggleAlarm,
  });

  final ShuttleTrip trip;
  final ShuttleAlarmController controller;
  final ValueChanged<bool> onToggleAlarm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final alarmLabel = trip.alarmLabel;
    final enabled = controller.isEnabled(trip);
    final busy = controller.isBusy(trip);
    final nextRun = controller.nextRunLabel(trip);
    return Container(
      key: ValueKey('bus-trip-${trip.id}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${trip.number}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                _TimeBlock(label: 'Departs', time: trip.departureLabel),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.arrow_forward,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                _TimeBlock(label: 'Arrives', time: trip.arrivalLabel),
              ],
            ),
          ),
          if (alarmLabel != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Alarm $alarmLabel',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: enabled ? scheme.primary : scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      enabled && nextRun != null ? nextRun : '2h before',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 2),
                Switch(
                  key: ValueKey('bus-alarm-switch-${trip.id}'),
                  value: enabled,
                  onChanged: busy ? null : onToggleAlarm,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  const _TimeBlock({required this.label, required this.time});

  final String label;
  final String time;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10.5,
          ),
        ),
        Text(
          time,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
