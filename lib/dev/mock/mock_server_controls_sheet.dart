import 'package:flutter/material.dart';

import 'mock_server_controls.dart';

class MockServerControlsSheet extends StatelessWidget {
  const MockServerControlsSheet({
    super.key,
    required this.controls,
    this.onScenarioChanged,
    this.onOnlineChanged,
    this.onSpeedChanged,
    this.onRevisionChanged,
    this.onClockChanged,
    this.onResetServerRecords,
    this.onClearLocalCache,
  });

  final MockServerControls controls;
  final ValueChanged<MockServerScenario>? onScenarioChanged;
  final ValueChanged<bool>? onOnlineChanged;
  final ValueChanged<bool>? onSpeedChanged;
  final ValueChanged<int>? onRevisionChanged;
  final VoidCallback? onClockChanged;
  final Future<void> Function()? onResetServerRecords;
  final Future<void> Function()? onClearLocalCache;

  static const _scenarios = [
    MockServerScenario.succeed,
    MockServerScenario.serverBusy,
    MockServerScenario.rateLimit,
    MockServerScenario.timeout,
    MockServerScenario.loseResponseAfterCommit,
    MockServerScenario.malformedResponse,
    MockServerScenario.expireToken,
    MockServerScenario.invalidRequest,
    MockServerScenario.denyRefresh,
    MockServerScenario.staleContent,
  ];

  static const _labels = {
    MockServerScenario.succeed: 'Succeed',
    MockServerScenario.serverBusy: 'Server busy (503)',
    MockServerScenario.rateLimit: 'Rate limit (429 with Retry-After)',
    MockServerScenario.timeout: 'Timeout',
    MockServerScenario.loseResponseAfterCommit: 'Lose response after commit',
    MockServerScenario.malformedResponse: 'Malformed response',
    MockServerScenario.expireToken: 'Expire token (401, refresh succeeds)',
    MockServerScenario.invalidRequest: 'Invalid request (400)',
    MockServerScenario.denyRefresh: 'Expire session now (refresh denied)',
    MockServerScenario.staleContent: 'Stale content',
  };

  void _select(BuildContext context, MockServerScenario scenario) {
    final next = controls.scenario == scenario
        ? MockServerScenario.none
        : scenario;
    controls.select(next);
    onScenarioChanged?.call(next);
    if (next == MockServerScenario.denyRefresh) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
    required Future<void> Function()? callback,
  }) async {
    if (callback == null) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (accepted == true) await callback();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: .92,
        child: Material(
          color: colors.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.tertiaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        child: Text(
                          'DEV ONLY',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: colors.onTertiaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Mock server controls',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close mock server controls',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Demo & testing only. Changes affect the simulated server.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListenableBuilder(
                  listenable: controls,
                  builder: (context, _) => ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      _section(context, 'Network'),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Online')),
                          ButtonSegment(value: false, label: Text('Offline')),
                        ],
                        selected: {controls.online},
                        onSelectionChanged: (values) {
                          final online = values.first;
                          controls.setOnline(online);
                          onOnlineChanged?.call(online);
                        },
                      ),
                      const SizedBox(height: 16),
                      _section(context, 'Speed'),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Fast')),
                          ButtonSegment(value: true, label: Text('Slow (~4s)')),
                        ],
                        selected: {controls.slow},
                        onSelectionChanged: (values) {
                          final slow = values.first;
                          controls.setSlow(slow);
                          onSpeedChanged?.call(slow);
                        },
                      ),
                      const SizedBox(height: 16),
                      _section(context, 'Server revision'),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 1, label: Text('Revision 1')),
                          ButtonSegment(value: 2, label: Text('Revision 2')),
                        ],
                        selected: {controls.revision},
                        onSelectionChanged: (values) {
                          final revision = values.first;
                          controls.setRevision(revision);
                          onRevisionChanged?.call(revision);
                        },
                      ),
                      const SizedBox(height: 16),
                      _section(context, 'Next submit outcome'),
                      DropdownButtonFormField<MockFaultFrequency>(
                        key: ValueKey(controls.frequency),
                        initialValue: controls.frequency,
                        decoration: const InputDecoration(
                          labelText: 'Apply outcome',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final value in MockFaultFrequency.values)
                            DropdownMenuItem(
                              value: value,
                              child: Text(value.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) controls.setFrequency(value);
                        },
                      ),
                      const SizedBox(height: 8),
                      for (final scenario in _scenarios)
                        _scenarioRow(context, scenario),
                      const SizedBox(height: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              controls.activeFaultSummary,
                              key: const ValueKey('active-fault-summary'),
                              style: TextStyle(
                                color: colors.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _section(context, 'Clock'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              controls.advanceClock(const Duration(hours: 1));
                              onClockChanged?.call();
                            },
                            child: const Text('+1 hour'),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              controls.advanceClock(const Duration(hours: 25));
                              onClockChanged?.call();
                            },
                            child: const Text('+25 hours'),
                          ),
                          TextButton(
                            onPressed: () {
                              controls.resetClock();
                              onClockChanged?.call();
                            },
                            child: const Text('Reset clock'),
                          ),
                        ],
                      ),
                      Text(
                        'Clock offset: ${_offsetLabel(controls.clockOffset)}',
                      ),
                      const SizedBox(height: 12),
                      _section(context, 'Reset actions'),
                      OutlinedButton.icon(
                        onPressed: onResetServerRecords == null
                            ? null
                            : () => _confirmAction(
                                context,
                                title: 'Reset mock server records?',
                                message:
                                    'This deletes saved mock acknowledgements. It does not clear learner drafts.',
                                action: 'Reset records',
                                callback: onResetServerRecords,
                              ),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Reset server records'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onClearLocalCache == null
                            ? null
                            : () => _confirmAction(
                                context,
                                title: 'Clear downloaded lessons?',
                                message:
                                    'This removes the cached lesson catalog. Saved answers and submissions remain.',
                                action: 'Clear cache',
                                callback: onClearLocalCache,
                              ),
                        icon: const Icon(Icons.cleaning_services_outlined),
                        label: const Text('Clear local cache'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scenarioRow(BuildContext context, MockServerScenario scenario) {
    final selected = controls.scenario == scenario;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _select(context, scenario),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
            child: Row(
              children: [
                Expanded(child: Text(_labels[scenario]!)),
                Checkbox(
                  value: selected,
                  onChanged: (_) => _select(context, scenario),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  String _offsetLabel(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    if (hours == 0 && minutes == 0) return '0';
    return '${hours >= 0 ? '+' : ''}${hours}h ${minutes.abs()}m';
  }
}
