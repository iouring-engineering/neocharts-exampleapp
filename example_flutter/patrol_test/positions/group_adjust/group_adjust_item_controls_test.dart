import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/enums/order_action.dart';
import 'package:nxtchart/src/enums/order_type.dart';
import 'package:nxtchart/src/presentation/blocs/positions/positions_bloc.dart';
import 'package:nxtchart/src/models/symbol_info.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:nxtchart/src/presentation/widgets/custom_stepper_field.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import '../../helpers.dart';

// The adjust-to item card of Group Adjust -- what each strike added from the
// option chain gets:
//   - A Buy and a Sell button, a delete icon, a price field and a lot stepper,
//     all keyed by the strike's symbol id, so several items never collide.
//   - The price starts at the strike's live price; it is read-only on Market
//     and editable on Limit. The lots start at one and never drop below one.
//   - Both side buttons run the same toggle (AdjustItemOrderAction flips the
//     item between buy and sell), so tapping the side that is NOT selected
//     switches to it; what tapping the selected one does is left untested.
//   - The chart is pumped directly in portrait (the drawer tabs need it) with
//     the seeded position and Group Adjust started on it. The option chain
//     above the panel never finishes loading in that setup, so strikes are
//     added the way a chain tap does it -- the positions bloc's AddItemToAdjust
//     with real contracts from the host's option chain.
// Pumps are fixed-length: the live chart keeps frames coming.

const _positionId = 'NIFTY_normal';

PositionsBloc _bloc(PatrolIntegrationTester $) =>
    $.tester.element(find.byType(ChartBody).first).read<PositionsBloc>();

List<String> _items(PatrolIntegrationTester $) =>
    _bloc($).state.adjustToItems.map((i) => i.symbol.id).toList();

OrderAction _side(PatrolIntegrationTester $, String id) =>
    _bloc($).state.adjustToItems
        .firstWhere((i) => i.symbol.id == id)
        .orderAction;

Finder _buy(String id) =>
    find.byKey(Key(ChartTestKeys.groupAdjustItemBuyBtn(id)));
Finder _sell(String id) =>
    find.byKey(Key(ChartTestKeys.groupAdjustItemSellBtn(id)));
Finder _delete(String id) =>
    find.byKey(Key(ChartTestKeys.groupAdjustItemDeleteBtn(id)));
Finder _priceOuter(String id) =>
    find.byKey(Key(ChartTestKeys.groupAdjustItemPriceField(id)));
Finder _qtyOuter(String id) =>
    find.byKey(Key(ChartTestKeys.groupAdjustItemQtyField(id)));

TextField _price(PatrolIntegrationTester $, String id) =>
    $.tester.widget<TextField>(
      find.descendant(of: _priceOuter(id), matching: find.byType(TextField)),
    );

TextEditingController _lots(PatrolIntegrationTester $, String id) =>
    $.tester.widget<CustomStepperField>(_qtyOuter(id)).controller;

Future<void> _settle(PatrolIntegrationTester $, [int ms = 700]) =>
    $.tester.pump(Duration(milliseconds: ms));

// The option contracts strikes are taken from.
late List<SymbolInfo> _contracts;

// Chart in portrait with the seeded long position and Group Adjust started on
// it (the "Adjust To" panel shows).
Future<void> _openChain(PatrolIntegrationTester $) async {
  grantAllFeatures();
  final host = NeoChartsRepository();
  await $.pumpWidget(
    MaterialApp(
      home: NeoChartPage(
        host: host,
        oco: host,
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
  _contracts = (await host.optionChain('NIFTY'))
      .where((s) => s.id.endsWith('CE') || s.id.endsWith('PE'))
      .toList();
  host.seedPosition(productType: 'normal');
  await openPositionsPanel($);
  final row = find.byKey(Key(ChartTestKeys.positionListItem(_positionId)));
  await waitUntilPresent($, row);
  await $.tester.ensureVisible(row);
  await $.pumpAndSettle();
  await $.tester.tap(
    find.byKey(Key(ChartTestKeys.positionListCheckbox(_positionId))),
  );
  await $.pumpAndSettle();
  await waitUntilPresent($, find.byKey(Key(ChartTestKeys.groupAdjustBtn)));
  await $.tester.tap(find.byKey(Key(ChartTestKeys.groupAdjustBtn)));
  await $.pumpAndSettle();
  await waitUntilPresent($, find.text('Adjust To'));
  await _settle($);
}

// Adds contract number [index] as an adjust-to item.
Future<void> _addStrike(PatrolIntegrationTester $, int index) async {
  _bloc($).add(AddItemToAdjust(symbol: _contracts[index]));
  await _settle($, 1000);
}

// Adds one strike and returns its symbol id.
Future<String> _openWithOneItem(PatrolIntegrationTester $) async {
  await _openChain($);
  await _addStrike($, 0);
  expect(_items($), hasLength(1));

  return _items($).single;
}

Future<void> _close(PatrolIntegrationTester $) => tapOutsideModal($);

void main() {
  ignorePlatformSemanticsChanges();

  group('Group adjust item — card', () {
    patrolTest('a strike added from the chain gets all its controls', (
      $,
    ) async {
      final id = await _openWithOneItem($);

      expect(_buy(id), findsOneWidget);
      expect(_sell(id), findsOneWidget);
      expect(_delete(id), findsOneWidget);
      expect(_priceOuter(id), findsOneWidget);
      expect(_qtyOuter(id), findsOneWidget);

      await _close($);
    });

    patrolTest('the card shows the strike name and its LTP', ($) async {
      await _openWithOneItem($);
      final name = _bloc($).state.adjustToItems.single.symbol.name;

      expect(find.text(name), findsWidgets);
      expect(find.textContaining('LTP '), findsWidgets);

      await _close($);
    });

    patrolTest('the controls are keyed by the strike symbol id', ($) async {
      final id = await _openWithOneItem($);

      expect(id, matches(RegExp(r'^NIFTY.*(CE|PE)$')));
      expect(
        find.byKey(Key('chart_group_adjust_item_buy_btn_$id')),
        findsOneWidget,
      );

      await _close($);
    });
  });

  group('Group adjust item — lots', () {
    patrolTest('lots start at one', ($) async {
      final id = await _openWithOneItem($);

      expect(_lots($, id).text, '1');

      await _close($);
    });

    patrolTest('the plus button adds a lot', ($) async {
      final id = await _openWithOneItem($);

      await $.tester.tap(
        find
            .descendant(of: _qtyOuter(id), matching: find.byIcon(Icons.add))
            .first,
      );
      await _settle($, 400);

      expect(_lots($, id).text, '2');

      await _close($);
    });

    patrolTest('the minus button takes a lot off again', ($) async {
      final id = await _openWithOneItem($);
      final plus = find
          .descendant(of: _qtyOuter(id), matching: find.byIcon(Icons.add))
          .first;
      await $.tester.tap(plus);
      await _settle($, 400);
      await $.tester.tap(plus);
      await _settle($, 400);
      expect(_lots($, id).text, '3');

      await $.tester.tap(
        find
            .descendant(of: _qtyOuter(id), matching: find.byIcon(Icons.remove))
            .first,
      );
      await _settle($, 400);

      expect(_lots($, id).text, '2');

      await _close($);
    });

    patrolTest('lots never go below one', ($) async {
      final id = await _openWithOneItem($);
      final minus = find
          .descendant(of: _qtyOuter(id), matching: find.byIcon(Icons.remove))
          .first;

      await $.tester.tap(minus);
      await _settle($, 400);
      await $.tester.tap(minus);
      await _settle($, 400);

      expect(_lots($, id).text, '1');

      await _close($);
    });
  });

  group('Group adjust item — price', () {
    patrolTest('the price starts as a number', ($) async {
      final id = await _openWithOneItem($);

      expect(double.tryParse(_price($, id).controller!.text), isNotNull);

      await _close($);
    });

    patrolTest('the price is locked on Market', ($) async {
      final id = await _openWithOneItem($);

      expect(_bloc($).state.selectedOrderType, OrderType.market);
      expect(_price($, id).readOnly, isTrue);

      await _close($);
    });

    patrolTest('Limit unlocks the price and keeps an edited value', ($) async {
      final id = await _openWithOneItem($);

      await $.tester.tap(
        find.byKey(Key(ChartTestKeys.groupAdjustOrderTypeChip('limit'))),
      );
      await _settle($);
      _price($, id).controller!.text = '123.45';
      await _settle($, 400);

      expect(_price($, id).readOnly, isFalse);
      expect(_price($, id).controller!.text, '123.45');

      await _close($);
    });

    patrolTest('going back to Market locks the price again', ($) async {
      final id = await _openWithOneItem($);
      await $.tester.tap(
        find.byKey(Key(ChartTestKeys.groupAdjustOrderTypeChip('limit'))),
      );
      await _settle($);

      await $.tester.tap(
        find.byKey(Key(ChartTestKeys.groupAdjustOrderTypeChip('market'))),
      );
      await _settle($);

      expect(_price($, id).readOnly, isTrue);

      await _close($);
    });
  });

  group('Group adjust item — buy and sell', () {
    patrolTest('every item starts on one side', ($) async {
      final id = await _openWithOneItem($);

      expect(OrderAction.values, contains(_side($, id)));

      await _close($);
    });

    patrolTest('tapping the other side switches to it', ($) async {
      final id = await _openWithOneItem($);
      final start = _side($, id);
      final other = start == OrderAction.buy ? _sell(id) : _buy(id);

      await $.tester.tap(other);
      await _settle($, 500);

      expect(_side($, id), isNot(start));

      await _close($);
    });

    patrolTest('tapping the other side and back returns to the start', (
      $,
    ) async {
      final id = await _openWithOneItem($);
      final start = _side($, id);
      final first = start == OrderAction.buy ? _sell(id) : _buy(id);
      final second = start == OrderAction.buy ? _buy(id) : _sell(id);

      await $.tester.tap(first);
      await _settle($, 500);
      await $.tester.tap(second);
      await _settle($, 500);

      expect(_side($, id), start);

      await _close($);
    });
  });

  group('Group adjust item — several items', () {
    patrolTest('two strikes make two cards with their own controls', ($) async {
      await _openChain($);
      await _addStrike($, 0);
      await _addStrike($, 3);

      final ids = _items($);

      expect(ids, hasLength(2));
      expect(ids.toSet(), hasLength(2));
      for (final id in ids) {
        expect(_delete(id), findsOneWidget);
        expect(_qtyOuter(id), findsOneWidget);
      }

      await _close($);
    });

    patrolTest('deleting one card leaves the other', ($) async {
      await _openChain($);
      await _addStrike($, 0);
      await _addStrike($, 3);
      final ids = _items($);

      await $.tester.tap(_delete(ids.first));
      await _settle($);

      expect(_items($), [ids.last]);
      expect(_delete(ids.first), findsNothing);
      expect(_delete(ids.last), findsOneWidget);

      await _close($);
    });

    patrolTest('lots are kept per card', ($) async {
      await _openChain($);
      await _addStrike($, 0);
      await _addStrike($, 3);
      final ids = _items($);

      await $.tester.tap(
        find
            .descendant(
              of: _qtyOuter(ids.first),
              matching: find.byIcon(Icons.add),
            )
            .first,
      );
      await _settle($, 400);

      expect(_lots($, ids.first).text, '2');
      expect(_lots($, ids.last).text, '1');

      await _close($);
    });

    patrolTest('switching one card side leaves the other alone', ($) async {
      await _openChain($);
      await _addStrike($, 0);
      await _addStrike($, 3);
      final ids = _items($);
      final startFirst = _side($, ids.first);
      final startLast = _side($, ids.last);
      final other = startFirst == OrderAction.buy
          ? _sell(ids.first)
          : _buy(ids.first);

      await $.tester.tap(other);
      await _settle($, 500);

      expect(_side($, ids.first), isNot(startFirst));
      expect(_side($, ids.last), startLast);

      await _close($);
    });
  });
}
