import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/widgets/replay_chart/replay_transport_bar.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Bar replay:
//   - The app bar's replay icon (ChartTestKeys.replayBtn) is only rendered
//     when NeoChartConfig.replayChartEnabled is set (the example app does)
//     and the license grants charts-replay (grantAllFeatures() does).
//   - Tapping it calls ReplayController.beginSelecting(): the clock opens
//     on the latest bar, paused, *and* waits for the user to pick an
//     earlier start candle. So the transport bar (ReplayTransportBar) and
//     the select banner are both visible straight after the tap.
//   - While replay is open the same key (replayBtn) renders the REPLAY chip
//     instead of the icon; tapping the chip exits replay.
//   - The speed label cycles through ReplayController.speeds ('1x', ...) and
//     wraps; Next is disabled (onTap null) while playing.
//   - Picking the start candle by tapping the chart is not covered here: it
//     needs a pixel position on the canvas, which has no widget to find.

final _replayBtn = find.byKey(Key(ChartTestKeys.replayBtn));
final _selectClose = find.byKey(Key(ChartTestKeys.replaySelectCloseBtn));
final _play = find.byKey(ReplayTransportBar.playKey);
final _next = find.byKey(ReplayTransportBar.nextKey);
final _stats = find.byKey(ReplayTransportBar.statsKey);
final _restart = find.byKey(ReplayTransportBar.restartKey);
final _speed = find.byKey(ReplayTransportBar.speedKey);
final _close = find.byKey(ReplayTransportBar.closeKey);

Future<void> _openReplay(PatrolIntegrationTester $) async {
  await waitUntilPresent($, _replayBtn);
  await $.tester.tap(_replayBtn);
  await $.pumpAndSettle();
}

Future<void> _exitReplayViaCloseButton(PatrolIntegrationTester $) async {
  await $.tester.tap(_close);
  await $.pumpAndSettle();
}

Icon _playIcon(PatrolIntegrationTester $) => $.tester.widget<Icon>(
  find.descendant(of: _play, matching: find.byType(Icon)),
);

String _speedLabel(PatrolIntegrationTester $) => $.tester
    .widget<Text>(find.descendant(of: _speed, matching: find.byType(Text)))
    .data!;

void main() {
  ignorePlatformSemanticsChanges();

  group('Replay — entry', () {
    patrolTest('the replay icon is shown once the chart has candles', (
      $,
    ) async {
      await openChartAndAwaitLoad($);

      expect(_replayBtn, findsOneWidget);
      expect(_play, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });

    patrolTest('tapping it opens the transport bar with every control', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      expect(_play, findsOneWidget);
      expect(_next, findsOneWidget);
      expect(_stats, findsOneWidget);
      expect(_restart, findsOneWidget);
      expect(_speed, findsOneWidget);
      expect(_close, findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _exitReplayViaCloseButton($);
    });

    patrolTest('opening replay waits for a start candle (banner shown)', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      expect(_selectClose, findsOneWidget);
      // Opens paused.
      expect(_playIcon($).icon, Icons.play_arrow_rounded);

      await _exitReplayViaCloseButton($);
    });

    patrolTest('the banner close icon hides it but keeps replay open', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      await $.tester.tap(_selectClose);
      await $.pumpAndSettle();

      expect(_selectClose, findsNothing);
      expect(_play, findsOneWidget);

      await _exitReplayViaCloseButton($);
    });
  });

  group('Replay — transport controls', () {
    patrolTest('Next bar steps without leaving replay or erroring', ($) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      await $.tester.tap(_next);
      await $.pumpAndSettle();
      await $.tester.tap(_next);
      await $.pumpAndSettle();

      expect(_play, findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _exitReplayViaCloseButton($);
    });

    patrolTest('Play starts the clock and Pause stops it', ($) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      await $.tester.tap(_play);
      await $.tester.pump(const Duration(milliseconds: 300));
      expect(_playIcon($).icon, Icons.pause_rounded);
      // Playing also dismisses the start-pick banner.
      expect(_selectClose, findsNothing);

      await $.tester.tap(_play);
      await $.tester.pump(const Duration(milliseconds: 300));
      expect(_playIcon($).icon, Icons.play_arrow_rounded);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _exitReplayViaCloseButton($);
    });

    patrolTest('the speed button cycles and wraps back to the first', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      final first = _speedLabel($);
      final seen = <String>{first};
      // Speeds wrap, so pressing until the label repeats must terminate.
      for (var i = 0; i < 10; i++) {
        await $.tester.tap(_speed);
        await $.pumpAndSettle();
        final label = _speedLabel($);
        if (label == first) break;
        seen.add(label);
      }

      expect(seen.length, greaterThan(1));
      expect(_speedLabel($), first);

      await _exitReplayViaCloseButton($);
    });

    patrolTest('the stats button opens the replay overview', ($) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      await $.tester.tap(_stats);
      await $.pumpAndSettle();

      expect($(Key(ChartTestKeys.errorState)), findsNothing);
      // The overview is a dialog above the chart: dismiss it by tapping the
      // barrier, then confirm the transport bar is still usable.
      await tapOutsideModal($);
      expect(_play, findsOneWidget);

      await _exitReplayViaCloseButton($);
    });

    patrolTest('Restart asks for a new start point and stays open', ($) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);
      // Play then pause ends the selecting phase (and its banner), so the
      // banner reappearing below can only come from Restart.
      await $.tester.tap(_play);
      await $.tester.pump(const Duration(milliseconds: 300));
      await $.tester.tap(_play);
      await $.pumpAndSettle();
      expect(_selectClose, findsNothing);

      await $.tester.tap(_restart);
      await $.pumpAndSettle();

      expect(_selectClose, findsOneWidget);
      expect(_play, findsOneWidget);

      await _exitReplayViaCloseButton($);
    });
  });

  group('Replay — exit', () {
    patrolTest('the transport bar close button returns to live', ($) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);

      await _exitReplayViaCloseButton($);

      expect(_play, findsNothing);
      expect(_selectClose, findsNothing);
      expect(_replayBtn, findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });

    patrolTest('tapping the REPLAY chip in the app bar exits replay', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);
      expect(_play, findsOneWidget);

      // While replay is open the replay button is the REPLAY chip.
      await $.tester.tap(_replayBtn);
      await $.pumpAndSettle();

      expect(_play, findsNothing);
      expect(_replayBtn, findsOneWidget);
    });

    patrolTest('replay can be reopened after exiting', ($) async {
      await openChartAndAwaitLoad($);
      await _openReplay($);
      await _exitReplayViaCloseButton($);

      await _openReplay($);

      expect(_play, findsOneWidget);
      expect(_selectClose, findsOneWidget);

      await _exitReplayViaCloseButton($);
    });
  });
}
