import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// The crosshair OHLCV readout on touch:
//   - A long press on the chart starts a sticky crosshair and a readout
//     (O, H, L, C, V and Chg%) appears; lifting the finger leaves both in
//     place, and a plain tap on the chart dismisses them.
//   - While the finger is still down after the long press, dragging moves the
//     crosshair, so the readout follows to another candle.
//   - The crosshair and readout are drawn from chart state without widget
//     keys, so tests locate the readout by its "Chg%" label and read the
//     texts inside the same Wrap.
// Pumps are fixed-length: the live chart keeps frames coming.

final _chart = find.byType(ChartBody);
final _readout = find.text('Chg%');

Future<void> _pump(PatrolIntegrationTester $, [int ms = 400]) =>
    $.tester.pump(Duration(milliseconds: ms));

// A point inside the chart, away from the top-left legend and the edges.
Offset _chartPoint(
  PatrolIntegrationTester $, {
  double fx = 0.5,
  double fy = 0.5,
}) {
  final rect = $.tester.getRect(_chart.first);

  return Offset(rect.left + rect.width * fx, rect.top + rect.height * fy);
}

// Long-presses [at], then lifts the finger. The crosshair stays (sticky).
Future<void> _longPress(PatrolIntegrationTester $, Offset at) async {
  final gesture = await $.tester.startGesture(
    at,
    kind: PointerDeviceKind.touch,
  );
  await _pump($, 900);
  await gesture.up();
  await _pump($);
}

// Every text inside the readout's Wrap, in order.
List<String> _readoutTexts(PatrolIntegrationTester $) {
  final wrap = find.ancestor(of: _readout, matching: find.byType(Wrap)).first;

  return find
      .descendant(of: wrap, matching: find.byType(Text))
      .evaluate()
      .map((e) => (e.widget as Text).data ?? '')
      .toList();
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Crosshair tooltip — show and hide', () {
    patrolTest('there is no readout before the chart is touched', ($) async {
      await openChartAndAwaitLoad($);

      expect(_readout, findsNothing);
    });

    patrolTest('a long press shows the readout', ($) async {
      await openChartAndAwaitLoad($);

      await _longPress($, _chartPoint($));

      expect(_readout, findsOneWidget);
    });

    patrolTest('the readout lists O, H, L, C, V and Chg%', ($) async {
      await openChartAndAwaitLoad($);
      await _longPress($, _chartPoint($));

      final texts = _readoutTexts($);

      for (final label in ['O', 'H', 'L', 'C', 'V', 'Chg%']) {
        expect(texts, contains(label));
      }
      // Each label is followed by its value, so twice as many texts.
      expect(texts.length, greaterThanOrEqualTo(12));
    });

    patrolTest('the readout stays after the finger lifts', ($) async {
      await openChartAndAwaitLoad($);

      await _longPress($, _chartPoint($));
      await _pump($, 1000);

      expect(_readout, findsOneWidget);
    });

    patrolTest('tapping the chart dismisses the readout', ($) async {
      await openChartAndAwaitLoad($);
      await _longPress($, _chartPoint($));
      expect(_readout, findsOneWidget);

      await $.tester.tapAt(_chartPoint($, fx: 0.3, fy: 0.4));
      await _pump($, 600);

      expect(_readout, findsNothing);
    });

    patrolTest('a long press can be started again after dismissing', ($) async {
      await openChartAndAwaitLoad($);
      await _longPress($, _chartPoint($));
      await $.tester.tapAt(_chartPoint($, fx: 0.3, fy: 0.4));
      await _pump($, 600);
      expect(_readout, findsNothing);

      await _longPress($, _chartPoint($, fx: 0.4));

      expect(_readout, findsOneWidget);
    });
  });

  group('Crosshair tooltip — following the finger', () {
    patrolTest('dragging after the long press moves to another candle', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      final start = _chartPoint($, fx: 0.6);

      final gesture = await $.tester.startGesture(
        start,
        kind: PointerDeviceKind.touch,
      );
      await _pump($, 900);
      expect(_readout, findsOneWidget);
      final before = _readoutTexts($);

      for (var n = 0; n < 10; n++) {
        await gesture.moveBy(const Offset(-25, 0));
        await _pump($, 60);
      }
      final after = _readoutTexts($);
      await gesture.up();
      await _pump($);

      expect(after, isNot(equals(before)));
      expect(_readout, findsOneWidget);
    });
  });
}
