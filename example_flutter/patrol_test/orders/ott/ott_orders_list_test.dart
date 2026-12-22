import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/datasources/mock_chart_data_source.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/enums/order_action.dart';
import 'package:nxtchart/src/presentation/blocs/orders/orders_bloc.dart';
import 'package:nxtchart/src/presentation/pages/orders/ott/ott_order_pad.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import '../../helpers.dart';

// OTT groups in the Orders list, and modifying / cancelling a pending one:
//   - A group whose entry has not triggered yet is one row: a Buy / Sell
//     badge, the symbol, its quantity, an "OTT" chip and "Trigger @ price".
//     Tapping the row expands it to list the SL / TP exit legs it carries.
//   - A pending group has a modify and a cancel action. Modify opens the OTT
//     pad pre-filled from the group, with a single MODIFY button instead of
//     Buy / Sell; cancel opens a confirm dialog and, once confirmed, sends
//     cancelOttOrder and the group leaves the list.
// Groups are seeded with NeoChartsRepository.seedOttOrder; what the host was
// asked to do is read from its ottRequests. The chart is pumped directly in
// portrait so the host gets the OTT capability and the drawer tabs exist.

Future<NeoChartsRepository> _open(PatrolIntegrationTester $) async {
  grantAllFeatures();
  final host = NeoChartsRepository();
  await $.pumpWidget(
    MaterialApp(
      home: NeoChartPage(
        host: host,
        oco: host,
        ott: host,
        alerts: host,
        oiAnalytics: host,
        intradayAnalytics: host,
        fetchFunds: host.fetchFunds,
        fetchTopOptions: host.fetchTopOptions,
        supportedResolutions: demoResolutions,
        nativeResolutions: demoResolutions,
        config: const NeoChartConfig(
          defaultOrientation: NeoChartOrientation.portrait,
        ),
      ),
    ),
  );
  await $.pumpAndSettle();
  await waitUntilAbsent(
    $,
    find.byKey(Key(ChartTestKeys.loadingState)),
    timeout: const Duration(seconds: 30),
  );

  return host;
}

Future<void> _settle(PatrolIntegrationTester $, [int ms = 600]) =>
    $.tester.pump(Duration(milliseconds: ms));

// Seeds a group, then opens the Orders drawer tab on it.
Future<NeoChartsRepository> _openWithGroup(
  PatrolIntegrationTester $, {
  bool isBuy = true,
  bool withStop = false,
  bool withTarget = false,
}) async {
  final host = await _open($);
  host.seedOttOrder(
    isBuy: isBuy,
    triggerOffset: isBuy ? 30 : -30,
    stopOffset: withStop ? (isBuy ? 10 : -10) : null,
    targetOffset: withTarget ? (isBuy ? 60 : -60) : null,
  );
  await _settle($);
  await openOrdersPanel($);
  await waitUntilPresent($, find.text('OTT'));

  return host;
}

OrdersBloc _orders(PatrolIntegrationTester $) =>
    $.tester.element(find.text('OTT').first).read<OrdersBloc>();

// The group row's own action row: the expand arrow's Row also holds the
// modify and cancel buttons (modify first, cancel second), each a bare
// GestureDetector around an icon.
Finder get _actionRow => find
    .ancestor(
      of: find.byIcon(Icons.keyboard_arrow_down),
      matching: find.byType(Row),
    )
    .first;

Finder get _actions =>
    find.descendant(of: _actionRow, matching: find.byType(GestureDetector));

Future<void> _expand(PatrolIntegrationTester $) async {
  await $.tester.tap(find.text('OTT').first);
  await _settle($);
}

Future<void> _tapModify(PatrolIntegrationTester $) async {
  await $.tester.tap(_actions.at(0));
  await $.pumpAndSettle();
}

Future<void> _tapCancel(PatrolIntegrationTester $) async {
  await $.tester.tap(_actions.at(1));
  await $.pumpAndSettle();
}

void main() {
  ignorePlatformSemanticsChanges();

  group('OTT orders list — rows', () {
    patrolTest('a pending group is listed with an OTT chip', ($) async {
      await _openWithGroup($);

      expect(find.text('OTT'), findsOneWidget);
    });

    patrolTest('the row shows the entry trigger price', ($) async {
      await _openWithGroup($);

      expect(find.textContaining('Trigger @'), findsOneWidget);
    });

    patrolTest('the row shows the group quantity', ($) async {
      await _openWithGroup($);

      expect(find.text('${MockChartDataSource.lotSize}'), findsWidgets);
    });

    patrolTest('a Buy group has the Buy badge', ($) async {
      await _openWithGroup($);

      expect(_orders($).state.ottOrders.values.single.side, OrderAction.buy);
    });

    patrolTest('a Sell group is listed too', ($) async {
      await _openWithGroup($, isBuy: false);

      expect(_orders($).state.ottOrders.values.single.side, OrderAction.sell);
      expect(find.text('OTT'), findsOneWidget);
    });

    patrolTest('two groups are two rows', ($) async {
      final host = await _openWithGroup($);
      host.seedOttOrder(isBuy: false, triggerOffset: -40);
      await _settle($);

      expect(find.text('OTT'), findsNWidgets(2));
    });

    patrolTest('exit legs stay hidden until the row is expanded', ($) async {
      await _openWithGroup($, withStop: true, withTarget: true);

      expect(find.text('SL'), findsNothing);
      expect(find.text('TP'), findsNothing);
    });

    patrolTest('expanding a group lists both exit legs', ($) async {
      await _openWithGroup($, withStop: true, withTarget: true);

      await _expand($);

      expect(find.text('SL'), findsOneWidget);
      expect(find.text('TP'), findsOneWidget);
    });

    patrolTest('a group with only a stop loss lists just that leg', ($) async {
      await _openWithGroup($, withStop: true);

      await _expand($);

      expect(find.text('SL'), findsOneWidget);
      expect(find.text('TP'), findsNothing);
    });

    patrolTest('a group with only a target lists just that leg', ($) async {
      await _openWithGroup($, withTarget: true);

      await _expand($);

      expect(find.text('TP'), findsOneWidget);
      expect(find.text('SL'), findsNothing);
    });

    patrolTest('tapping the row again folds the legs away', ($) async {
      await _openWithGroup($, withStop: true);
      await _expand($);

      await _expand($);

      expect(find.text('SL'), findsNothing);
    });
  });

  group('OTT orders list — modify', () {
    patrolTest('a pending group offers modify and cancel', ($) async {
      await _openWithGroup($);

      expect(_actions, findsNWidgets(2));
    });

    patrolTest('modify opens the OTT pad with a MODIFY button', ($) async {
      await _openWithGroup($);

      await _tapModify($);

      expect(find.byType(OttOrderPad), findsOneWidget);
      expect(find.text('MODIFY'), findsOneWidget);
      expect(find.text('Buy'), findsNothing);
      expect(find.text('Sell'), findsNothing);
    });

    patrolTest('the pad is pre-filled from the group', ($) async {
      await _openWithGroup($, withStop: true, withTarget: true);
      final group = _orders($).state.ottOrders.values.single;

      await _tapModify($);

      final orders = _orders($);
      expect(
        double.parse(orders.ottTriggerPriceTC.text),
        closeTo(group.main.triggerPrice, 0.001),
      );
      expect(
        double.parse(orders.slTriggerPriceTC.text),
        closeTo(group.stopLoss!.triggerPrice, 0.001),
      );
      expect(
        double.parse(orders.tpTriggerPriceTC.text),
        closeTo(group.target!.triggerPrice, 0.001),
      );
    });

    patrolTest('a group without exit legs opens with both unticked', ($) async {
      await _openWithGroup($);

      await _tapModify($);

      expect(_orders($).slTriggerPriceTC.text, isEmpty);
      expect(_orders($).tpTriggerPriceTC.text, isEmpty);
    });

    patrolTest('MODIFY sends modifyOttOrder with the same group id', ($) async {
      final host = await _openWithGroup($);
      final groupId = _orders($).state.ottOrders.keys.single;
      await _tapModify($);

      await $.tester.tap(find.text('MODIFY'));
      await $.pumpAndSettle();

      expect(host.ottRequests.length, 1);
      expect(host.ottRequests.single.call, 'modify');
      expect(host.ottRequests.single.params.groupId, groupId);
      expect(find.byType(OttOrderPad), findsNothing);
    });

    patrolTest('a changed trigger reaches the host', ($) async {
      final host = await _openWithGroup($);
      final group = _orders($).state.ottOrders.values.single;
      await _tapModify($);
      final newTrigger = double.parse(
        (group.main.triggerPrice - 5).toStringAsFixed(2),
      );
      _orders($).ottTriggerPriceTC.text = newTrigger.toStringAsFixed(2);
      await _settle($);

      await $.tester.tap(find.text('MODIFY'));
      await $.pumpAndSettle();

      expect(host.ottRequests.single.params.triggerPrice, newTrigger);
    });

    patrolTest('the modified trigger shows in the list', ($) async {
      await _openWithGroup($);
      final group = _orders($).state.ottOrders.values.single;
      await _tapModify($);
      final newTrigger = double.parse(
        (group.main.triggerPrice - 5).toStringAsFixed(2),
      );
      _orders($).ottTriggerPriceTC.text = newTrigger.toStringAsFixed(2);
      await _settle($);

      await $.tester.tap(find.text('MODIFY'));
      await $.pumpAndSettle();
      await _settle($, 1000);

      expect(
        _orders($).state.ottOrders.values.single.main.triggerPrice,
        newTrigger,
      );
    });

    patrolTest('closing the pad changes nothing', ($) async {
      final host = await _openWithGroup($);
      await _tapModify($);

      await $.tester.tap(find.byIcon(Icons.close).first);
      await $.pumpAndSettle();

      expect(find.byType(OttOrderPad), findsNothing);
      expect(host.ottRequests, isEmpty);
    });
  });

  group('OTT orders list — cancel', () {
    patrolTest('cancel asks for confirmation first', ($) async {
      final host = await _openWithGroup($);

      await _tapCancel($);

      expect(
        find.byKey(Key(ChartTestKeys.cancelOrderConfirmBtn)),
        findsOneWidget,
      );
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('confirming sends cancelOttOrder for the group', ($) async {
      final host = await _openWithGroup($);
      final groupId = _orders($).state.ottOrders.keys.single;
      await _tapCancel($);

      await $.tester.tap(find.byKey(Key(ChartTestKeys.cancelOrderConfirmBtn)));
      await $.pumpAndSettle();

      expect(host.ottRequests.length, 1);
      expect(host.ottRequests.single.call, 'cancel');
      expect(host.ottRequests.single.params.groupId, groupId);
    });

    patrolTest('the cancel carries the exit legs the group had', ($) async {
      final host = await _openWithGroup($, withStop: true, withTarget: true);
      await _tapCancel($);

      await $.tester.tap(find.byKey(Key(ChartTestKeys.cancelOrderConfirmBtn)));
      await $.pumpAndSettle();

      final params = host.ottRequests.single.params;
      expect(params.stopTriggerPrice, isNotNull);
      expect(params.targetTriggerPrice, isNotNull);
    });

    patrolTest('a cancelled group leaves the list', ($) async {
      await _openWithGroup($);
      final orders = _orders($);
      await _tapCancel($);

      await $.tester.tap(find.byKey(Key(ChartTestKeys.cancelOrderConfirmBtn)));
      await $.pumpAndSettle();
      await _settle($, 1000);

      expect(orders.state.ottOrders, isEmpty);
    });

    patrolTest('keeping the order leaves it in place', ($) async {
      final host = await _openWithGroup($);
      await _tapCancel($);

      await $.tester.tap(find.byIcon(Icons.close).first);
      await $.pumpAndSettle();

      expect(
        find.byKey(Key(ChartTestKeys.cancelOrderConfirmBtn)),
        findsNothing,
      );
      expect(host.ottRequests, isEmpty);
      expect(_orders($).state.ottOrders.length, 1);
    });

    patrolTest('cancelling one group leaves another', ($) async {
      final host = await _openWithGroup($);
      host.seedOttOrder(isBuy: false, triggerOffset: -40);
      await _settle($);
      await _tapCancel($);

      await $.tester.tap(find.byKey(Key(ChartTestKeys.cancelOrderConfirmBtn)));
      await $.pumpAndSettle();
      await _settle($, 1000);

      expect(_orders($).state.ottOrders.length, 1);
    });
  });
}
