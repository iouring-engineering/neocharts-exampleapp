import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/enums/order_action.dart';
import 'package:nxtchart/src/models/indicators/g_graph_trade_markers.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:nxtchart/src/shared/constants.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';
import 'orders/orders_test_helpers.dart';

// Trade markers: the buy / sell arrows the chart draws for a symbol's
// completed orders (the demo app turns them on with NeoChartConfig.
// tradeMarkers):
//   - They are a graph on the main panel (id g-trade-markers) that re-reads
//     the order list at every paint: only COMPLETED orders on the charted
//     symbol count, so an open limit order draws nothing.
//   - The arrows are canvas-drawn without widget keys, so tests read the
//     graph's own order list and the fills tooltip that a long press on a
//     candle shows ("Buy 75 @ 22100.00", one line per fill).
//   - Past trade history (tradeHistory) only feeds the web replay's "Past
//     Trades" pill, so it has no mobile UI to test here.
// The example host never fills an order it is sent (they stay open), so the
// tests seed completed orders with NeoChartsRepository.seedFilledOrder. Every
// test opens a fresh chart against a fresh mock host, so no order exists
// until the test adds one. Pumps are fixed-length: the live chart
// keeps frames coming.

final _chartBody = find.byType(ChartBody);

ChartBloc _bloc(PatrolIntegrationTester $) =>
    $.tester.element(_chartBody.first).read<ChartBloc>();

GGraphTradeMarkers? _markers(PatrolIntegrationTester $) =>
    _bloc($).state.chart
            ?.findPanelByID(Constants.mainPanel)
            ?.findGraphById(Constants.tradeMarkersGraph)
        as GGraphTradeMarkers?;

// The completed orders the markers would draw.
List<OrderAction> _drawn(PatrolIntegrationTester $) =>
    _markers($)!.ordersProvider().map((o) => o.orderAction).toList();

// Opens the chart on a mock host the test can seed.
Future<NeoChartsRepository> _open(PatrolIntegrationTester $) async {
  final mock = NeoChartsRepository();
  await openChartAndAwaitLoad($, hostOverride: mock);

  return mock;
}

Future<void> _settle(PatrolIntegrationTester $, [int ms = 1000]) =>
    $.tester.pump(Duration(milliseconds: ms));

// Waits for [count] completed orders to reach the markers.
Future<void> _waitDrawn(PatrolIntegrationTester $, int count) async {
  for (var n = 0; n < 40 && _drawn($).length != count; n++) {
    await $.tester.pump(const Duration(milliseconds: 250));
  }
}

// Screen position of the newest candle (where a just-placed order sits).
Offset _newestCandle(PatrolIntegrationTester $) {
  final chart = _bloc($).state.chart!;
  final area = chart.findPanelByID(Constants.mainPanel)!.graphArea();
  final last = chart.dataSource.dataList.length - 1;
  final x = chart.pointViewPort.pointToPosition(area, last.toDouble());

  return $.tester.getTopLeft(_chartBody.first) + Offset(x, area.center.dy);
}

// Long-presses [at] and leaves the finger down; returns the gesture.
Future<TestGesture> _hold(PatrolIntegrationTester $, Offset at) async {
  final gesture = await $.tester.startGesture(
    at,
    kind: PointerDeviceKind.touch,
  );
  await $.tester.pump(const Duration(milliseconds: 900));

  return gesture;
}

final _fillLine = find.textContaining(RegExp(r'^(Buy|Sell) \d+ @ '));

// Long-presses at the newest candle and, if no fills tooltip shows (the press
// can land a pixel or two off the candle, or a new candle can start under the
// finger), lifts and tries again a little to either side. Returns the held
// gesture of the attempt that showed it, or the last attempt.
Future<TestGesture> _holdOnFill(PatrolIntegrationTester $) async {
  final base = _newestCandle($);
  late TestGesture gesture;
  for (final dx in const [0.0, -4.0, 4.0, -8.0, 8.0, -14.0]) {
    gesture = await _hold($, base + Offset(dx, 0));
    if (_fillLine.evaluate().isNotEmpty) return gesture;
    await gesture.up();
    await $.tester.pump(const Duration(milliseconds: 400));
  }

  return _hold($, base);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Trade markers — graph', () {
    patrolTest('the chart carries the trade markers graph', ($) async {
      await _open($);

      expect(_markers($), isNotNull);
      expect(_markers($)!.visible, isTrue);
    });

    patrolTest('it draws nothing before any order is placed', ($) async {
      await _open($);

      expect(_drawn($), isEmpty);
    });
  });

  group('Trade markers — which orders count', () {
    patrolTest('a filled market buy is drawn as a buy', ($) async {
      final mock = await _open($);

      mock.seedFilledOrder(isBuy: true);
      await _waitDrawn($, 1);

      expect(_drawn($), [OrderAction.buy]);
    });

    patrolTest('a filled market sell is drawn as a sell', ($) async {
      final mock = await _open($);

      mock.seedFilledOrder(isBuy: false);
      await _waitDrawn($, 1);

      expect(_drawn($), [OrderAction.sell]);
    });

    patrolTest('a buy followed by a sell draws both', ($) async {
      final mock = await _open($);

      mock.seedFilledOrder(isBuy: true);
      await _waitDrawn($, 1);
      mock.seedFilledOrder(isBuy: false);
      await _waitDrawn($, 2);

      expect(_drawn($), unorderedEquals([OrderAction.buy, OrderAction.sell]));
    });

    patrolTest('an open limit order draws nothing', ($) async {
      await _open($);

      await placeLimitOrder($, isBuy: true);
      await _settle($, 2000);

      expect(_drawn($), isEmpty);
    });
  });

  group('Trade markers — fills tooltip', () {
    patrolTest('long-pressing the candle with a fill lists it', ($) async {
      final mock = await _open($);
      mock.seedFilledOrder(isBuy: true);
      await _waitDrawn($, 1);
      await _settle($);

      final gesture = await _holdOnFill($);

      expect(_fillLine, findsWidgets);
      expect(find.textContaining(RegExp(r'^Buy \d+ @ [\d.]+$')), findsWidgets);

      await gesture.up();
    });

    patrolTest('a sell is listed as Sell', ($) async {
      final mock = await _open($);
      mock.seedFilledOrder(isBuy: false);
      await _waitDrawn($, 1);
      await _settle($);

      final gesture = await _holdOnFill($);

      expect(find.textContaining(RegExp(r'^Sell \d+ @ ')), findsWidgets);
      expect(find.textContaining(RegExp(r'^Buy \d+ @ ')), findsNothing);

      await gesture.up();
    });

    patrolTest('a candle with no fill shows no fills tooltip', ($) async {
      final mock = await _open($);
      mock.seedFilledOrder(isBuy: true);
      await _waitDrawn($, 1);
      await _settle($);

      // Well to the left of the newest candle.
      final far = _newestCandle($) - const Offset(300, 0);
      final gesture = await _hold($, far);

      expect(_fillLine, findsNothing);

      await gesture.up();
    });

    patrolTest('no fills tooltip before any order is placed', ($) async {
      await _open($);

      final gesture = await _hold($, _newestCandle($));

      expect(_fillLine, findsNothing);

      await gesture.up();
    });
  });
}
