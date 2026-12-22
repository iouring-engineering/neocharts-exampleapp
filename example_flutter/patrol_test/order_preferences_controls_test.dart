import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/order_type.dart';
import 'package:nxtchart/src/presentation/blocs/order_pref/order_pref_bloc.dart';
import 'package:nxtchart/src/presentation/pages/chart_view.dart';
import 'package:nxtchart/src/presentation/pages/scalper_view.dart';
import 'package:nxtchart/src/presentation/widgets/custom_stepper_field.dart';
import 'package:nxtchart/src/presentation/widgets/chart_menu/single_chart_prompt.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// The Order Preferences menu's controls, beyond order_preferences_test.dart's
// Index-tab round trip:
//   - One-Tap tab: two rows -- "One-Tap Buy/Sell" and "Exit from chart" --
//     each a Market / Limit toggle with a hint under it. Nothing is saved
//     until Apply, which writes both defaults to the order-pref bloc.
//   - Index tab: an index chip, then per side (call, put) a strike-type
//     dropdown (ITM / ATM / OTM), an offset stepper that is read-only on ATM,
//     and a lots stepper that never drops below 1.
//   - The menu only exists in the dual-panel (index call/put) layout, which
//     is itself a persisted preference, and the saved defaults persist too, so
//     every test starts from the single chart, goes dual, and puts the layout
//     and any saved default back at the end.
// Pumps use the shared helpers' settles: the menu animates and the chart keeps
// streaming.

const _marketHint = 'Sends market order directly to the exchange';
const _limitHint = 'Buy limit at best offer, sell limit at best bid price.';

final _dual = find.byType(ScalperView);
final _single = find.byType(ChartView);
final _prompt = find.byType(SingleChartPrompt);
final _toggle = find.byKey(Key(ChartTestKeys.menuToggleBtn));

Finder _row(String layout) => find.byKey(Key(ChartTestKeys.layoutRow(layout)));

Future<void> _openLayoutTab(PatrolIntegrationTester $) async {
  await $.tester.tap(_toggle.first);
  await $.pumpAndSettle();
  final rail = find.byKey(Key(ChartTestKeys.menuRailLayout));
  for (var n = 0; n < 4 && _row('indexCallPut').evaluate().isEmpty; n++) {
    await $.tester.ensureVisible(rail);
    await $.tester.pump(const Duration(milliseconds: 400));
    await $.tester.tap(rail);
    await $.tester.pump(const Duration(milliseconds: 800));
  }
  await waitUntilPresent($, _row('indexCallPut'));
}

Future<void> _pickLayout(PatrolIntegrationTester $, String layout) async {
  final row = _row(layout);
  await $.tester.ensureVisible(row);
  await $.pumpAndSettle();
  await $.tester.tap(row);
  await $.pumpAndSettle();
}

Future<void> _resetToSingle(PatrolIntegrationTester $) async {
  if (_dual.evaluate().isEmpty) return;
  await _openLayoutTab($);
  await _pickLayout($, 'singleChart');
  await waitUntilPresent($, _prompt);
  await $.tester.tap(
    find.descendant(of: _prompt, matching: find.byType(InkWell)).first,
  );
  await $.pumpAndSettle();
  await waitUntilPresent($, _single);
}

OrderPrefBloc _bloc(PatrolIntegrationTester $) =>
    $.tester.element(_dual.first).read<OrderPrefBloc>();

// Single chart -> index call/put layout -> Order Preferences menu open.
Future<void> _openPrefs(PatrolIntegrationTester $, {String? tab}) async {
  await openChartAndAwaitLoad($);
  await _resetToSingle($);
  await _openLayoutTab($);
  await _pickLayout($, 'indexCallPut');
  await waitUntilAbsent($, _row('indexCallPut'));
  await waitUntilPresent($, _dual);
  await _openPrefsMenu($);
  if (tab != null) await switchOrderPrefsTab($, tab);
}

// helpers.dart's openOrderPrefsMenu taps the rail item where it sits, but in
// landscape the rail is taller than the screen and that tap can land on
// nothing (the menu then stays on Intervals), so bring the item on screen and
// retry until the preferences tabs are up.
Future<void> _openPrefsMenu(PatrolIntegrationTester $) async {
  await $.tester.tap(_toggle.first);
  await $.pumpAndSettle();
  final rail = find.byKey(Key(ChartTestKeys.menuRailOrderPrefs));
  final tab = find.byKey(Key(ChartTestKeys.orderPrefsTab('oneTap')));
  for (var n = 0; n < 4 && tab.evaluate().isEmpty; n++) {
    await $.tester.ensureVisible(rail);
    await $.tester.pump(const Duration(milliseconds: 400));
    await $.tester.tap(rail);
    await $.tester.pump(const Duration(milliseconds: 800));
  }
  await waitUntilPresent($, tab);
}

// Closes the menu, puts the saved defaults back and returns to single chart.
Future<void> _finish(PatrolIntegrationTester $) async {
  // A "Changes Applied" snackbar from Apply hangs over the top of the screen
  // for a few seconds and can swallow the menu toggle's tap.
  await $.tester.pump(const Duration(seconds: 4));
  await closeOrderPrefsMenu($);
  _bloc($)
    ..add(const SetDefaultOrderType(orderType: OrderType.market))
    ..add(const SetDefaultExitOrderType(orderType: OrderType.market));
  await $.tester.pump(const Duration(milliseconds: 500));
  await _resetToSingle($);
}

Finder _toggleBtn(String row, OrderType type) =>
    find.byKey(Key(ChartTestKeys.orderPrefsOneTapToggle(row, type.name)));

Future<void> _pickType(
  PatrolIntegrationTester $,
  String row,
  OrderType type,
) async {
  await $.tester.tap(_toggleBtn(row, type));
  await $.pumpAndSettle();
}

Finder _fieldIn(String key) {
  final outer = find.byKey(Key(key));
  final inner = find.descendant(of: outer, matching: find.byType(TextField));

  return inner.evaluate().isNotEmpty ? inner : outer;
}

TextField _textField(PatrolIntegrationTester $, String key) =>
    $.tester.widget<TextField>(_fieldIn(key));

String _lots(PatrolIntegrationTester $, String side) =>
    _textField($, ChartTestKeys.orderPrefsLotsField(side)).controller!.text;

String _offset(PatrolIntegrationTester $, String side) =>
    _textField($, ChartTestKeys.orderPrefsOffsetField(side)).controller!.text;

// The stepper's own flag: the TextField inside is read-only whenever the app's
// custom keypad is in use, locked or not.
bool _offsetLocked(PatrolIntegrationTester $, String side) => $.tester
    .widget<CustomStepperField>(
      find.ancestor(
        of: _fieldIn(ChartTestKeys.orderPrefsOffsetField(side)),
        matching: find.byType(CustomStepperField),
      ),
    )
    .readOnly;

Future<void> _tap(PatrolIntegrationTester $, String key) async {
  await $.tester.tap(find.byKey(Key(key)));
  await $.pumpAndSettle();
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Order preferences — tabs', () {
    patrolTest('offers the One-Tap and Indices tabs', ($) async {
      await _openPrefs($);

      expect(
        find.byKey(Key(ChartTestKeys.orderPrefsTab('oneTap'))),
        findsOneWidget,
      );
      expect(
        find.byKey(Key(ChartTestKeys.orderPrefsTab('indices'))),
        findsOneWidget,
      );

      await _finish($);
    });

    patrolTest('the Index tab offers an index chip', ($) async {
      await _openPrefs($, tab: 'indices');

      expect(findByKeyPrefix('chart_order_prefs_index_chip_'), findsWidgets);

      await _finish($);
    });
  });

  group('Order preferences — One-Tap tab', () {
    patrolTest('each row offers Market and Limit', ($) async {
      await _openPrefs($, tab: 'oneTap');

      for (final row in ['oneTap', 'exit']) {
        expect(_toggleBtn(row, OrderType.market), findsOneWidget);
        expect(_toggleBtn(row, OrderType.limit), findsOneWidget);
      }

      await _finish($);
    });

    patrolTest('both rows start on Market', ($) async {
      await _openPrefs($, tab: 'oneTap');

      expect(_bloc($).state.defaultOrderType, OrderType.market);
      expect(_bloc($).state.defaultExitOrderType, OrderType.market);
      expect(find.text(_marketHint), findsNWidgets(2));
      expect(find.text(_limitHint), findsNothing);

      await _finish($);
    });

    patrolTest('picking Limit on one row changes only that row hint', (
      $,
    ) async {
      await _openPrefs($, tab: 'oneTap');

      await _pickType($, 'oneTap', OrderType.limit);

      expect(find.text(_limitHint), findsOneWidget);
      expect(find.text(_marketHint), findsOneWidget);

      await _finish($);
    });

    patrolTest('nothing is saved until Apply', ($) async {
      await _openPrefs($, tab: 'oneTap');

      await _pickType($, 'oneTap', OrderType.limit);

      expect(_bloc($).state.defaultOrderType, OrderType.market);

      await _finish($);
    });

    patrolTest('Apply saves the One-Tap default and confirms', ($) async {
      await _openPrefs($, tab: 'oneTap');
      await _pickType($, 'oneTap', OrderType.limit);

      await applyOrderPrefs($, 'oneTap');

      expect(find.text('Changes Applied'), findsOneWidget);
      expect(_bloc($).state.defaultOrderType, OrderType.limit);
      expect(_bloc($).state.defaultExitOrderType, OrderType.market);

      await _finish($);
    });

    patrolTest('the exit default is saved on its own', ($) async {
      await _openPrefs($, tab: 'oneTap');
      await _pickType($, 'exit', OrderType.limit);

      await applyOrderPrefs($, 'oneTap');

      expect(_bloc($).state.defaultExitOrderType, OrderType.limit);
      expect(_bloc($).state.defaultOrderType, OrderType.market);

      await _finish($);
    });

    patrolTest('closing without Apply discards the change', ($) async {
      await _openPrefs($, tab: 'oneTap');
      await _pickType($, 'oneTap', OrderType.limit);

      await closeOrderPrefsMenu($);
      await _openPrefsMenu($);
      await switchOrderPrefsTab($, 'oneTap');

      expect(_bloc($).state.defaultOrderType, OrderType.market);
      expect(find.text(_marketHint), findsNWidgets(2));

      await _finish($);
    });

    patrolTest('a saved default is shown when the menu is reopened', ($) async {
      await _openPrefs($, tab: 'oneTap');
      await _pickType($, 'oneTap', OrderType.limit);
      await applyOrderPrefs($, 'oneTap');

      await closeOrderPrefsMenu($);
      await _openPrefsMenu($);
      await switchOrderPrefsTab($, 'oneTap');

      expect(find.text(_limitHint), findsOneWidget);
      expect(find.text(_marketHint), findsOneWidget);

      await _finish($);
    });
  });

  group('Order preferences — Index tab steppers', () {
    patrolTest('starts on ATM with offset 0 and one lot, both sides', (
      $,
    ) async {
      await _openPrefs($, tab: 'indices');

      for (final side in ['call', 'put']) {
        expect(_offset($, side), '0');
        expect(_offsetLocked($, side), isTrue);
        expect(_lots($, side), '1');
      }

      await _finish($);
    });

    patrolTest('the lots plus button adds a lot', ($) async {
      await _openPrefs($, tab: 'indices');

      await _tap($, ChartTestKeys.orderPrefsLotsIncrementBtn('call'));

      expect(_lots($, 'call'), '2');

      await _finish($);
    });

    patrolTest('the lots minus button takes a lot off again', ($) async {
      await _openPrefs($, tab: 'indices');
      await incrementOrderPrefsLots($, side: 'call', times: 2);
      expect(_lots($, 'call'), '3');

      await _tap($, ChartTestKeys.orderPrefsLotsDecrementBtn('call'));

      expect(_lots($, 'call'), '2');

      await _finish($);
    });

    patrolTest('lots never go below one', ($) async {
      await _openPrefs($, tab: 'indices');

      await _tap($, ChartTestKeys.orderPrefsLotsDecrementBtn('call'));
      await _tap($, ChartTestKeys.orderPrefsLotsDecrementBtn('call'));

      expect(_lots($, 'call'), '1');

      await _finish($);
    });

    patrolTest('call and put lots are independent', ($) async {
      await _openPrefs($, tab: 'indices');

      await incrementOrderPrefsLots($, side: 'call', times: 2);

      expect(_lots($, 'call'), '3');
      expect(_lots($, 'put'), '1');

      await _finish($);
    });
  });

  group('Order preferences — Index tab strike offset', () {
    patrolTest('choosing ITM unlocks the offset and starts it at 1', ($) async {
      await _openPrefs($, tab: 'indices');

      await setOrderPrefsStrikeType($, side: 'call', label: 'ITM');

      expect(_offsetLocked($, 'call'), isFalse);
      expect(_offset($, 'call'), '1');

      await _finish($);
    });

    patrolTest('choosing OTM unlocks the offset too', ($) async {
      await _openPrefs($, tab: 'indices');

      await setOrderPrefsStrikeType($, side: 'put', label: 'OTM');

      expect(_offsetLocked($, 'put'), isFalse);
      expect(_offset($, 'put'), '1');

      await _finish($);
    });

    patrolTest('the offset plus and minus buttons step it', ($) async {
      await _openPrefs($, tab: 'indices');
      await setOrderPrefsStrikeType($, side: 'call', label: 'ITM');

      await incrementOrderPrefsOffset($, side: 'call');
      expect(_offset($, 'call'), '2');

      await _tap($, ChartTestKeys.orderPrefsOffsetDecrementBtn('call'));
      expect(_offset($, 'call'), '1');

      await _finish($);
    });

    patrolTest('going back to ATM zeroes and locks the offset', ($) async {
      await _openPrefs($, tab: 'indices');
      await setOrderPrefsStrikeType($, side: 'call', label: 'ITM');
      await incrementOrderPrefsOffset($, side: 'call');

      await setOrderPrefsStrikeType($, side: 'call', label: 'ATM');

      expect(_offset($, 'call'), '0');
      expect(_offsetLocked($, 'call'), isTrue);

      await _finish($);
    });

    patrolTest('a strike type on one side leaves the other on ATM', ($) async {
      await _openPrefs($, tab: 'indices');

      await setOrderPrefsStrikeType($, side: 'call', label: 'ITM');

      expect(_offsetLocked($, 'put'), isTrue);
      expect(_offset($, 'put'), '0');

      await _finish($);
    });
  });

  group('Order preferences — Index tab saving', () {
    patrolTest('Apply keeps the lots when the menu is reopened', ($) async {
      await _openPrefs($, tab: 'indices');
      await incrementOrderPrefsLots($, side: 'call', times: 2);
      await applyOrderPrefs($, 'indices');
      expect(find.text('Changes Applied'), findsOneWidget);

      await closeOrderPrefsMenu($);
      await _openPrefsMenu($);
      await switchOrderPrefsTab($, 'indices');

      expect(_lots($, 'call'), '3');

      // Put the saved preference back to one lot.
      await _tap($, ChartTestKeys.orderPrefsLotsDecrementBtn('call'));
      await _tap($, ChartTestKeys.orderPrefsLotsDecrementBtn('call'));
      await applyOrderPrefs($, 'indices');
      expect(_lots($, 'call'), '1');

      await _finish($);
    });
  });
}
