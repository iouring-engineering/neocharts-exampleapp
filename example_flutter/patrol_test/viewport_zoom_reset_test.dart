import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Pan, pinch-zoom and the viewport reset button:
//   - Dragging pans the time axis and pinching zooms it; either marks the
//     viewport as moved, which reveals a refresh button at the chart's
//     bottom-right. Tapping it snaps back to the default window (latest
//     candles, default zoom) and hides it again.
//   - The reset button's ChartTestKeys.resetViewportBtn is not attached to
//     any widget, so it is found by its refresh icon inside the chart.
//   - The window is read from the chart's point viewport (start/end/range
//     in candles) and the zoom/range debug labels. The live chart keeps
//     ticking, so comparisons allow a small tolerance.
// Pumps are fixed-length: the live chart keeps frames coming.

final _chart = find.byType(ChartBody);
final _reset = find.descendant(
  of: _chart,
  matching: find.byIcon(Icons.refresh_rounded),
);

Future<void> _pump(PatrolIntegrationTester $, [int ms = 500]) =>
    $.tester.pump(Duration(milliseconds: ms));

Rect _rect(PatrolIntegrationTester $) => $.tester.getRect(_chart.first);

// The chart's time-axis window, in candles.
({double start, double end, double range}) _window(PatrolIntegrationTester $) {
  final vp = $.tester
      .element(_chart.first)
      .read<ChartBloc>()
      .state
      .chart!
      .pointViewPort;

  return (start: vp.startPoint, end: vp.endPoint, range: vp.pointRangeSize);
}

String _zoomLabel(PatrolIntegrationTester $) =>
    $.tester.widget<Text>(find.byKey(Key(ChartTestKeys.debugZoomLevel))).data!;

// Drags the chart horizontally by [dx] (positive = towards older candles).
Future<void> _pan(PatrolIntegrationTester $, double dx) async {
  final c = _rect($).center;
  final gesture = await $.tester.startGesture(c, kind: PointerDeviceKind.touch);
  const steps = 10;
  for (var n = 0; n < steps; n++) {
    await gesture.moveBy(Offset(dx / steps, 0));
    await $.tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await _pump($);
}

// Two fingers either side of the centre moving [spread] px apart each
// (positive = zoom in, negative = zoom out).
Future<void> _pinch(PatrolIntegrationTester $, double spread) async {
  final c = _rect($).center;
  const gap = 60.0;
  final a = await $.tester.startGesture(
    c + const Offset(-gap, 0),
    pointer: 101,
    kind: PointerDeviceKind.touch,
  );
  final b = await $.tester.startGesture(
    c + const Offset(gap, 0),
    pointer: 102,
    kind: PointerDeviceKind.touch,
  );
  const steps = 12;
  for (var n = 0; n < steps; n++) {
    await a.moveBy(Offset(-spread / steps, 0));
    await b.moveBy(Offset(spread / steps, 0));
    await $.tester.pump(const Duration(milliseconds: 16));
  }
  await a.up();
  await b.up();
  await _pump($);
}

Future<void> _tapReset(PatrolIntegrationTester $) async {
  await $.tester.tap(_reset.first);
  await _pump($, 800);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Viewport — reset button', () {
    patrolTest('is hidden until the chart is moved', ($) async {
      await openChartAndAwaitLoad($);

      expect(_reset, findsNothing);
    });

    patrolTest('panning reveals it', ($) async {
      await openChartAndAwaitLoad($);

      await _pan($, 250);

      expect(_reset, findsOneWidget);
    });

    patrolTest('tapping it hides it again', ($) async {
      await openChartAndAwaitLoad($);
      await _pan($, 250);

      await _tapReset($);

      expect(_reset, findsNothing);
    });

    patrolTest('pinch-zooming also reveals it', ($) async {
      await openChartAndAwaitLoad($);

      await _pinch($, 120);

      expect(_reset, findsOneWidget);
    });
  });

  group('Viewport — pan', () {
    patrolTest('dragging right moves to older candles', ($) async {
      await openChartAndAwaitLoad($);
      final before = _window($);

      await _pan($, 250);
      final after = _window($);

      expect(after.start, lessThan(before.start));
      expect(after.end, lessThan(before.end));
    });

    patrolTest('panning keeps the same number of candles in view', ($) async {
      await openChartAndAwaitLoad($);
      final before = _window($);

      await _pan($, 250);

      expect(_window($).range, closeTo(before.range, 1.5));
    });

    patrolTest('reset after a pan returns to the latest candles', ($) async {
      await openChartAndAwaitLoad($);
      final before = _window($);
      await _pan($, 250);

      await _tapReset($);
      final after = _window($);

      expect(after.end, closeTo(before.end, 3));
      expect(after.range, closeTo(before.range, 1.5));
    });
  });

  group('Viewport — zoom', () {
    patrolTest('pinching out zooms in: fewer candles in view', ($) async {
      await openChartAndAwaitLoad($);
      final before = _window($);

      await _pinch($, 160);

      expect(_window($).range, lessThan(before.range));
    });

    patrolTest('pinching in zooms out: more candles in view', ($) async {
      await openChartAndAwaitLoad($);
      final before = _window($);

      await _pinch($, -40);

      expect(_window($).range, greaterThan(before.range));
    });

    patrolTest('the zoom label follows the zoom level', ($) async {
      await openChartAndAwaitLoad($);
      final before = _zoomLabel($);

      await _pinch($, 160);

      expect(_zoomLabel($), isNot(before));
    });

    patrolTest('reset after a zoom restores the default zoom', ($) async {
      await openChartAndAwaitLoad($);
      final before = _window($);
      final beforeLabel = _zoomLabel($);
      await _pinch($, 160);
      expect(_window($).range, isNot(closeTo(before.range, 1.5)));

      await _tapReset($);

      expect(_window($).range, closeTo(before.range, 1.5));
      expect(_zoomLabel($), beforeLabel);
      expect(_reset, findsNothing);
    });
  });
}
