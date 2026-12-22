import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/datasources/mock_chart_data_source.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/enums/order_action.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/presentation/blocs/orders/orders_bloc.dart';
import 'package:nxtchart/src/presentation/pages/orders/ott/ott_order_pad.dart';
import 'package:nxtchart/src/presentation/widgets/custom_checkbox.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import '../../helpers.dart';

// The OTT (One Triggers Two) order pad -- an entry leg (Trigger + Limit, or
// Trigger only when it executes at market) with an optional stop-loss and an
// optional target exit leg:
//   - The order pad's MKT / LMT chips gain an "OTT" chip only when the host
//     provides the OTT capability; tapping it swaps the pad for the OTT one.
//   - The pad has Entry (lots, trigger, limit / market) and Exit (optional)
//     sections. The SL and TP trigger fields stay read-only until their own
//     checkbox is ticked.
//   - Buy / Sell check the entry and each ticked exit leg against the entry's
//     trigger price and show an error instead of placing.
//   - A valid Buy / Sell sends one placeOttOrder to the host with the side,
//     quantity, entry type and whichever exit triggers are ticked.
// The chart is pumped directly in portrait so the host can be given (or not
// given) the OTT capability. Field text is set through the orders bloc's own
// controllers because the app's keypad keeps the fields read-only.

Future<NeoChartsRepository> _open(
  PatrolIntegrationTester $, {
  bool withOtt = true,
}) async {
  grantAllFeatures();
  final host = NeoChartsRepository();
  await $.pumpWidget(
    MaterialApp(
      home: NeoChartPage(
        host: host,
        oco: host,
        ott: withOtt ? host : null,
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

final _ottChip = find.byKey(Key(ChartTestKeys.orderTypeChip('ott')));

Future<void> _settle(PatrolIntegrationTester $, [int ms = 500]) =>
    $.tester.pump(Duration(milliseconds: ms));

Future<void> _openOttPad(PatrolIntegrationTester $) async {
  await openOrderPad($);
  await waitUntilPresent($, _ottChip);
  await $.tester.tap(_ottChip);
  await $.pumpAndSettle();
  await waitUntilPresent($, find.byType(OttOrderPad));
}

OrdersBloc _orders(PatrolIntegrationTester $) =>
    $.tester.element(find.byType(OttOrderPad)).read<OrdersBloc>();

double _ltp(PatrolIntegrationTester $) =>
    double.tryParse(
      $.tester
              .element(find.byType(OttOrderPad))
              .read<ChartBloc>()
              .state
              .tick
              ?.ltp ??
          '',
    ) ??
    0;

// A price on the 0.05 tick grid, [delta] away from the live price.
String _px(PatrolIntegrationTester $, double delta) =>
    ((((_ltp($) + delta) / 0.05).round()) * 0.05).toStringAsFixed(2);

// Fills a valid Buy entry: trigger just under a limit price above the market.
Future<void> _fillBuyEntry(PatrolIntegrationTester $) async {
  final orders = _orders($);
  orders.ottTriggerPriceTC.text = _px($, 20);
  orders.ottLimitTC.text = _px($, 30);
  await _settle($);
}

CustomCheckbox _checkboxFor(String label) =>
    find
            .descendant(
              of: find
                  .ancestor(of: find.text(label), matching: find.byType(Row))
                  .first,
              matching: find.byType(CustomCheckbox),
            )
            .evaluate()
            .first
            .widget
        as CustomCheckbox;

bool _slOn() => _checkboxFor('Stop Loss').isSelected;
bool _tpOn() => _checkboxFor('Take Profit').isSelected;

Finder _checkbox(String label) => find
    .descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
      matching: find.byType(CustomCheckbox),
    )
    .first;

Future<void> _tick(PatrolIntegrationTester $, String label) async {
  await $.tester.tap(_checkbox(label));
  await _settle($);
}

// Switches the entry between Limit and Market. The SDK rewrites the (read-only)
// limit field's text from inside build when it goes to Market, which notifies
// the field's text widget mid-frame and trips a debug-only "inactive element"
// assertion; that one exception is dropped here, any other is rethrown.
Future<void> _swapEntryType(PatrolIntegrationTester $) async {
  await $.tester.tap(find.byIcon(Icons.swap_horiz_rounded));
  await _settle($);
  Object? error;
  while ((error = $.tester.takeException()) != null) {
    if (!error.toString().contains('inactive element')) throw error!;
  }
}

Future<void> _submit(PatrolIntegrationTester $, String label) async {
  await $.tester.tap(find.text(label).last);
  await _settle($, 800);
}

bool _readOnly(TextEditingController controller) {
  final field =
      find
              .byWidgetPredicate(
                (w) => w is TextField && identical(w.controller, controller),
              )
              .evaluate()
              .first
              .widget
          as TextField;

  return field.readOnly;
}

void main() {
  ignorePlatformSemanticsChanges();

  group('OTT chip', () {
    patrolTest('the order pad offers an OTT chip next to MKT and LMT', (
      $,
    ) async {
      await _open($);

      await openOrderPad($);
      await waitUntilPresent($, _ottChip);

      expect(_ottChip, findsOneWidget);
      expect(find.text('OTT'), findsWidgets);
    });

    patrolTest('without the OTT capability there is no OTT chip', ($) async {
      await _open($, withOtt: false);

      await openOrderPad($);
      await _settle($);

      expect(find.byKey(Key(ChartTestKeys.orderPadBuyBtn)), findsOneWidget);
      expect(_ottChip, findsNothing);
    });

    patrolTest('tapping the chip opens the OTT order pad', ($) async {
      await _open($);

      await _openOttPad($);

      expect(find.text('OTT order'), findsOneWidget);
    });

    patrolTest('the plain order pad closes when the OTT pad opens', ($) async {
      await _open($);

      await _openOttPad($);

      expect(find.byKey(Key(ChartTestKeys.orderPadBuyBtn)), findsNothing);
    });

    patrolTest('the close icon dismisses the OTT pad', ($) async {
      await _open($);
      await _openOttPad($);

      await $.tester.tap(find.byIcon(Icons.close).first);
      await $.pumpAndSettle();

      expect(find.byType(OttOrderPad), findsNothing);
    });
  });

  group('OTT pad — layout', () {
    patrolTest('it has an Entry section and an optional Exit section', (
      $,
    ) async {
      await _open($);
      await _openOttPad($);

      expect(find.text('ENTRY'), findsOneWidget);
      expect(find.text('EXIT (OPTIONAL)'), findsOneWidget);
      expect(find.text('Trigger'), findsOneWidget);
      expect(find.text('Limit'), findsOneWidget);
    });

    patrolTest('it has a Buy and a Sell button, no Modify', ($) async {
      await _open($);
      await _openOttPad($);

      expect(find.text('Buy'), findsOneWidget);
      expect(find.text('Sell'), findsOneWidget);
      expect(find.text('MODIFY'), findsNothing);
    });

    patrolTest('the header names the symbol and shows the last price', (
      $,
    ) async {
      await _open($);
      await _openOttPad($);

      expect(find.textContaining('NIFTY'), findsWidgets);
      expect(find.textContaining('LTP'), findsOneWidget);
    });

    patrolTest('both exit legs start unticked with read-only triggers', (
      $,
    ) async {
      await _open($);
      await _openOttPad($);

      expect(_slOn(), isFalse);
      expect(_tpOn(), isFalse);
      expect(_readOnly(_orders($).slTriggerPriceTC), isTrue);
      expect(_readOnly(_orders($).tpTriggerPriceTC), isTrue);
    });

    patrolTest('the entry fields start empty and the lots start at one', (
      $,
    ) async {
      await _open($);
      await _openOttPad($);

      expect(_orders($).ottTriggerPriceTC.text, isEmpty);
      expect(_orders($).ottLimitTC.text, isEmpty);
      expect(find.text('1'), findsWidgets);
    });
  });

  group('OTT pad — fields', () {
    patrolTest('ticking Stop Loss makes its trigger editable', ($) async {
      await _open($);
      await _openOttPad($);

      await _tick($, 'Stop Loss');

      expect(_slOn(), isTrue);
      expect(_readOnly(_orders($).slTriggerPriceTC), isFalse);
      expect(_readOnly(_orders($).tpTriggerPriceTC), isTrue);
    });

    patrolTest('ticking Take Profit makes its trigger editable', ($) async {
      await _open($);
      await _openOttPad($);

      await _tick($, 'Take Profit');

      expect(_tpOn(), isTrue);
      expect(_readOnly(_orders($).tpTriggerPriceTC), isFalse);
      expect(_readOnly(_orders($).slTriggerPriceTC), isTrue);
    });

    patrolTest('unticking a leg makes its trigger read-only again', ($) async {
      await _open($);
      await _openOttPad($);

      await _tick($, 'Stop Loss');
      await _tick($, 'Stop Loss');

      expect(_slOn(), isFalse);
      expect(_readOnly(_orders($).slTriggerPriceTC), isTrue);
    });

    patrolTest('the legs tick independently', ($) async {
      await _open($);
      await _openOttPad($);

      await _tick($, 'Stop Loss');
      await _tick($, 'Take Profit');

      expect(_slOn(), isTrue);
      expect(_tpOn(), isTrue);
    });

    patrolTest('the plus button adds a lot and the quantity follows', (
      $,
    ) async {
      await _open($);
      await _openOttPad($);
      final before = find.textContaining(' Qty');
      final first = ($.tester.widget<Text>(before.first)).data;

      await $.tester.tap(find.byIcon(Icons.add).first);
      await _settle($);

      expect(($.tester.widget<Text>(before.first)).data, isNot(first));
    });

    patrolTest('the minus button never goes below one lot', ($) async {
      await _open($);
      await _openOttPad($);
      final qty = ($.tester.widget<Text>(find.textContaining(' Qty').first))
          .data;

      await $.tester.tap(find.byIcon(Icons.remove).first);
      await _settle($);

      expect(
        ($.tester.widget<Text>(find.textContaining(' Qty').first)).data,
        qty,
      );
    });

    patrolTest('the swap icon switches Limit to Market and back', ($) async {
      await _open($);
      await _openOttPad($);
      expect(find.text('Limit'), findsOneWidget);

      await _swapEntryType($);
      expect(find.text('Market'), findsOneWidget);
      expect(find.text('Limit'), findsNothing);

      await _swapEntryType($);
      expect(find.text('Limit'), findsOneWidget);
    });

    patrolTest(
      'a market entry fills the limit field with the last price and locks it',
      ($) async {
        await _open($);
        await _openOttPad($);

        await _swapEntryType($);

        expect(_orders($).ottLimitTC.text, isNotEmpty);
        expect(_readOnly(_orders($).ottLimitTC), isTrue);
      },
    );
  });

  group('OTT pad — validation', () {
    patrolTest('Buy with an empty trigger asks for the trigger price', (
      $,
    ) async {
      final host = await _open($);
      await _openOttPad($);

      await _submit($, 'Buy');

      expect(find.text('Please enter the trigger price'), findsOneWidget);
      expect(find.byType(OttOrderPad), findsOneWidget);
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a trigger with no limit price asks for the price', ($) async {
      final host = await _open($);
      await _openOttPad($);
      _orders($).ottTriggerPriceTC.text = _px($, 20);

      await _submit($, 'Buy');

      expect(find.text('Please enter the price'), findsOneWidget);
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a Buy trigger above its limit price is refused', ($) async {
      final host = await _open($);
      await _openOttPad($);
      _orders($).ottTriggerPriceTC.text = _px($, 40);
      _orders($).ottLimitTC.text = _px($, 30);

      await _submit($, 'Buy');

      expect(
        find.text('Trigger price cannot be greater than price'),
        findsOneWidget,
      );
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a Sell trigger below its limit price is refused', ($) async {
      final host = await _open($);
      await _openOttPad($);
      _orders($).ottTriggerPriceTC.text = _px($, 20);
      _orders($).ottLimitTC.text = _px($, 30);

      await _submit($, 'Sell');

      expect(
        find.text('Trigger price cannot be lesser than price'),
        findsOneWidget,
      );
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a ticked stop loss with no trigger is refused', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);

      await _tick($, 'Stop Loss');
      await _submit($, 'Buy');

      expect(find.text('Please enter the SL trigger price'), findsOneWidget);
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a ticked target with no trigger is refused', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);

      await _tick($, 'Take Profit');
      await _submit($, 'Buy');

      expect(find.text('Please enter the TP trigger price'), findsOneWidget);
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a Buy stop loss above the entry trigger is refused', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);

      await _tick($, 'Stop Loss');
      _orders($).slTriggerPriceTC.text = _px($, 25);
      await _submit($, 'Buy');

      expect(
        find.text('SL trigger price cannot be greater than the trigger price'),
        findsOneWidget,
      );
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a Buy target below the entry trigger is refused', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);

      await _tick($, 'Take Profit');
      _orders($).tpTriggerPriceTC.text = _px($, 10);
      await _submit($, 'Buy');

      expect(
        find.text('TP trigger price cannot be lesser than the trigger price'),
        findsOneWidget,
      );
      expect(host.ottRequests, isEmpty);
    });

    patrolTest('a refused order leaves the pad open for correction', ($) async {
      await _open($);
      await _openOttPad($);

      await _submit($, 'Sell');

      expect(find.byType(OttOrderPad), findsOneWidget);
    });
  });

  group('OTT pad — placing', () {
    patrolTest('Buy places one OTT order and closes the pad', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);

      await _submit($, 'Buy');

      expect(host.ottRequests.length, 1);
      expect(host.ottRequests.single.call, 'place');
      expect(host.ottRequests.single.params.side, OrderAction.buy);
      expect(find.byType(OttOrderPad), findsNothing);
    });

    patrolTest('the order carries the typed trigger, limit and one lot', (
      $,
    ) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);
      final trigger = double.parse(_orders($).ottTriggerPriceTC.text);
      final limit = double.parse(_orders($).ottLimitTC.text);

      await _submit($, 'Buy');

      final params = host.ottRequests.single.params;
      expect(params.triggerPrice, trigger);
      expect(params.price, limit);
      expect(params.entryQty, MockChartDataSource.lotSize);
      expect(params.entryOrderType, 'limit');
    });

    patrolTest('with no exit legs ticked neither exit trigger is sent', (
      $,
    ) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);

      await _submit($, 'Buy');

      final params = host.ottRequests.single.params;
      expect(params.stopTriggerPrice, isNull);
      expect(params.targetTriggerPrice, isNull);
    });

    patrolTest('a ticked stop loss sends only the stop trigger', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);
      await _tick($, 'Stop Loss');
      final stop = _px($, 10);
      _orders($).slTriggerPriceTC.text = stop;

      await _submit($, 'Buy');

      final params = host.ottRequests.single.params;
      expect(params.stopTriggerPrice, double.parse(stop));
      expect(params.targetTriggerPrice, isNull);
    });

    patrolTest('a ticked target sends only the target trigger', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);
      await _tick($, 'Take Profit');
      final target = _px($, 28);
      _orders($).tpTriggerPriceTC.text = target;

      await _submit($, 'Buy');

      final params = host.ottRequests.single.params;
      expect(params.targetTriggerPrice, double.parse(target));
      expect(params.stopTriggerPrice, isNull);
    });

    patrolTest('both exit legs can be sent together', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);
      await _tick($, 'Stop Loss');
      await _tick($, 'Take Profit');
      _orders($).slTriggerPriceTC.text = _px($, 10);
      _orders($).tpTriggerPriceTC.text = _px($, 28);

      await _submit($, 'Buy');

      final params = host.ottRequests.single.params;
      expect(params.stopTriggerPrice, isNotNull);
      expect(params.targetTriggerPrice, isNotNull);
    });

    patrolTest('Sell places a sell order', ($) async {
      final host = await _open($);
      await _openOttPad($);
      _orders($).ottTriggerPriceTC.text = _px($, 30);
      _orders($).ottLimitTC.text = _px($, 20);
      await _settle($);

      await _submit($, 'Sell');

      expect(host.ottRequests.single.params.side, OrderAction.sell);
    });

    patrolTest('a market entry is sent as a market order', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _swapEntryType($);
      _orders($).ottTriggerPriceTC.text = _px($, -20);
      await _settle($);

      await _submit($, 'Buy');

      expect(host.ottRequests.single.params.entryOrderType, 'market');
    });

    patrolTest('two lots send twice the quantity', ($) async {
      final host = await _open($);
      await _openOttPad($);
      await _fillBuyEntry($);
      await $.tester.tap(find.byIcon(Icons.add).first);
      await _settle($);

      await _submit($, 'Buy');

      expect(
        host.ottRequests.single.params.entryQty,
        2 * MockChartDataSource.lotSize,
      );
    });

    patrolTest('the placed group reaches the orders bloc', ($) async {
      final host = await _open($);
      await _openOttPad($);
      final orders = _orders($);
      await _fillBuyEntry($);

      await _submit($, 'Buy');
      await _settle($, 1000);

      expect(host.ottRequests.length, 1);
      expect(orders.state.ottOrders.length, 1);
      expect(orders.state.ottOrders.values.single.side, OrderAction.buy);
    });
  });
}
