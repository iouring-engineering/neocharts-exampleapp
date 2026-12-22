import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Option chain content, beyond the open/close smoke tests in
// option_chain_test.dart:
//   - The strike column: ascending strikes in even steps around the spot,
//     each cell's key carrying the strike (e.g. ...strike_cell_22150.0),
//     tapping one leaves the single-chart symbol alone, and scrolling away
//     from the spot reveals "Go to ATM", which scrolls back.
//   - The expiry dropdown: its trigger shows the formatted expiry, opening it
//     lists the host's expiries (the example host has exactly one,
//     2026-12-24), and picking one closes it.
//   - The All / LTP / Greeks view tabs, which choose the data columns.
// The list is scrollable with bounce physics, so scrolling is confirmed by
// the strike keys that exist afterwards, never by the gesture alone.

const _expiry = '2026-12-24';
const _expiryLabel = '24 Dec 2026';
const _cellPrefix = 'chart_option_chain_strike_cell_';

Finder get _cells => findByKeyPrefix(_cellPrefix);
Finder _tab(String name) =>
    find.byKey(Key(ChartTestKeys.optionChainTypeTab(name)));
final _expiryTrigger = find.byKey(Key(ChartTestKeys.optionChainExpiryDropdown));
final _expiryOption = find.byKey(
  Key(ChartTestKeys.optionChainExpiryOption(_expiry)),
);
final _goToAtm = find.byKey(Key(ChartTestKeys.optionChainGoToAtmBtn));

// The strikes currently built, ascending.
List<double> _strikes() {
  final strikes =
      _cells
          .evaluate()
          .map((e) => (e.widget.key! as ValueKey<String>).value)
          .map((k) => double.parse(k.substring(_cellPrefix.length)))
          .toList()
        ..sort();

  return strikes;
}

// The chain's own vertical list. Dragging a strike's text does not move it,
// so drag the list itself.
Future<void> _scrollDown(PatrolIntegrationTester $, {int times = 8}) async {
  final list = find
      .ancestor(of: _cells.first, matching: find.byType(Scrollable))
      .first;
  for (var n = 0; n < times; n++) {
    await $.tester.drag(list, const Offset(0, -500));
    await $.tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _openChain(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await openOptionChain($);
  await waitUntilPresent($, _cells);
  await $.tester.pump(const Duration(seconds: 1));
}

Future<void> _selectView(PatrolIntegrationTester $, String name) async {
  await $.tester.tap(_tab(name));
  await $.tester.pump(const Duration(milliseconds: 800));
}

String? _chartedId(PatrolIntegrationTester $) => $.tester
    .element(find.byKey(Key(ChartTestKeys.chartTitleSymbolBtn)))
    .read<ChartBloc>()
    .state
    .symbol
    ?.id;

void main() {
  ignorePlatformSemanticsChanges();

  group('Option chain — strike column', () {
    patrolTest('lists several strikes in ascending order', ($) async {
      await _openChain($);

      final strikes = _strikes();

      expect(strikes.length, greaterThan(3));
      expect(strikes, orderedEquals([...strikes]..sort()));

      await closeOptionChain($);
    });

    patrolTest('strikes are evenly spaced', ($) async {
      await _openChain($);

      final strikes = _strikes();
      final steps = {
        for (var i = 1; i < strikes.length; i++) strikes[i] - strikes[i - 1],
      };

      expect(steps.length, 1);
      expect(steps.single, greaterThan(0));

      await closeOptionChain($);
    });

    patrolTest('each cell shows its own strike as text', ($) async {
      await _openChain($);

      for (final strike in _strikes()) {
        final cell = find.byKey(Key('$_cellPrefix$strike'));
        expect($.tester.widget<Text>(cell).data, strike.toInt().toString());
      }

      await closeOptionChain($);
    });

    patrolTest('tapping a strike keeps the chain open and the symbol', (
      $,
    ) async {
      await _openChain($);
      final before = _chartedId($);

      await $.tester.tap(_cells.first);
      await $.tester.pump(const Duration(seconds: 1));

      expect(
        find.byKey(Key(ChartTestKeys.optionChainTypeTab('all'))),
        findsOneWidget,
      );
      expect(_chartedId($), before);

      await closeOptionChain($);
    });

    patrolTest('scrolling away from the spot builds further strikes', (
      $,
    ) async {
      await _openChain($);
      final before = _strikes();

      await _scrollDown($);

      final after = _strikes();
      expect(after.last, greaterThan(before.last));

      await closeOptionChain($);
    });

    patrolTest('"Go to ATM" appears once scrolled away and scrolls back', (
      $,
    ) async {
      await _openChain($);
      final before = _strikes();

      await _scrollDown($);
      await $.tester.pump(const Duration(seconds: 1));
      expect(_goToAtm, findsOneWidget);

      await $.tester.tap(_goToAtm);
      await $.tester.pump(const Duration(seconds: 2));

      // Back at the spot: the strikes built around it are the first ones again.
      expect(_strikes().first, closeTo(before.first, 400));
      expect(_goToAtm, findsNothing);

      await closeOptionChain($);
    });
  });

  group('Option chain — expiry', () {
    patrolTest('the trigger shows the selected expiry, formatted', ($) async {
      await _openChain($);

      expect(
        find.descendant(of: _expiryTrigger, matching: find.text(_expiryLabel)),
        findsOneWidget,
      );

      await closeOptionChain($);
    });

    patrolTest('opening the dropdown lists the host expiry', ($) async {
      await _openChain($);

      await $.tester.tap(_expiryTrigger);
      await $.tester.pump(const Duration(seconds: 1));

      expect(_expiryOption, findsOneWidget);
      expect(
        find.descendant(of: _expiryOption, matching: find.text(_expiryLabel)),
        findsOneWidget,
      );

      await closeOptionChain($);
    });

    patrolTest('picking an expiry closes the list and keeps the strikes', (
      $,
    ) async {
      await _openChain($);
      final before = _strikes();

      await $.tester.tap(_expiryTrigger);
      await $.tester.pump(const Duration(seconds: 1));
      await $.tester.tap(_expiryOption);
      await $.tester.pump(const Duration(seconds: 2));

      expect(_expiryOption, findsNothing);
      expect(
        find.descendant(of: _expiryTrigger, matching: find.text(_expiryLabel)),
        findsOneWidget,
      );
      await waitUntilPresent($, _cells);
      expect(_strikes(), isNotEmpty);
      expect(_strikes().first, closeTo(before.first, 400));

      await closeOptionChain($);
    });
  });

  group('Option chain — view tabs', () {
    patrolTest('offers the All, LTP and Greeks tabs', ($) async {
      await _openChain($);

      expect(_tab('all'), findsOneWidget);
      expect(_tab('ltp'), findsOneWidget);
      expect(_tab('greeks'), findsOneWidget);

      await closeOptionChain($);
    });

    patrolTest('All shows every column, including Volume and OI change', (
      $,
    ) async {
      await _openChain($);

      expect(find.text('Volume'), findsWidgets);
      expect(find.text('OI Chg(%)'), findsWidgets);
      expect(find.text('Delta'), findsWidgets);
      expect(find.text('VWAP'), findsWidgets);

      await closeOptionChain($);
    });

    patrolTest('LTP shows only the price columns', ($) async {
      await _openChain($);

      await _selectView($, 'ltp');

      expect(find.text('LTP Chg(%)'), findsWidgets);
      expect(find.text('IV'), findsWidgets);
      expect(find.text('Volume'), findsNothing);
      expect(find.text('Delta'), findsNothing);
      expect(find.text('VWAP'), findsNothing);

      await closeOptionChain($);
    });

    patrolTest('Greeks shows the greek columns only', ($) async {
      await _openChain($);

      await _selectView($, 'greeks');

      for (final label in ['IV', 'Delta', 'Gamma', 'Theta', 'Vega']) {
        expect(find.text(label), findsWidgets);
      }
      expect(find.text('Volume'), findsNothing);
      expect(find.text('VWAP'), findsNothing);
      expect(find.text('OI Chg(%)'), findsNothing);

      await closeOptionChain($);
    });

    patrolTest('switching back to All restores the columns', ($) async {
      await _openChain($);

      await _selectView($, 'greeks');
      await _selectView($, 'all');

      expect(find.text('Volume'), findsWidgets);
      expect(find.text('OI Chg(%)'), findsWidgets);

      await closeOptionChain($);
    });

    patrolTest('the Strike column stays in every view', ($) async {
      await _openChain($);

      for (final view in ['ltp', 'greeks', 'all']) {
        await _selectView($, view);
        expect(find.text('Strike'), findsWidgets);
        expect(_cells, findsWidgets);
      }

      await closeOptionChain($);
    });
  });
}
