import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Built-in symbol search (no host override):
//   - The app bar's search icon opens a bottom sheet (portrait) with a text
//     field and a result list. An empty query lists the host's default
//     symbols; typing dispatches SearchSymbols, debounced, so tests wait
//     for the results to settle rather than assuming them after one pump.
//   - The mock host's searchSymbols() matches the query case-insensitively
//     against the symbol id or name. The default (empty-query) list is the
//     host's indices -- just INDIAVIX -- so tests search for other symbols
//     (RELIANCE, NIFTY) to be sure typing really drove the result.
//   - Tapping a result switches the chart to it and closes the sheet.
//   - search_override_test.dart covers the host `onOpenSearch` override and
//     search_perf_test.dart the frame budget; this file is the functional
//     flow.

const _resultPrefix = 'chart_symbol_search_result_';

final _field = find.byKey(Key(ChartTestKeys.symbolSearchField));

String? _chartedId(PatrolIntegrationTester $) => $.tester
    .element(find.byKey(Key(ChartTestKeys.symbolSearchBtn)))
    .read<ChartBloc>()
    .state
    .symbol
    ?.id;

Finder _result(String id) =>
    find.byKey(Key(ChartTestKeys.symbolSearchResultItem(id)));

// helpers.dart's openSymbolSearch ends in pumpAndSettle, which can time out
// here (the sheet sits over live-streaming data), so wait for the field.
Future<void> _open(PatrolIntegrationTester $) async {
  await $.tester.tap(find.byKey(Key(ChartTestKeys.symbolSearchBtn)));
  await waitUntilPresent($, _field);
  await $.tester.pump(const Duration(milliseconds: 300));
}

// The field is read-only while the app's custom keypad drives it, and
// enterText silently no-ops there (same as clearField/setField in
// helpers.dart), so set the controller directly -- its listener is what
// dispatches the search. The key sits on the TextField itself.
Future<void> _type(PatrolIntegrationTester $, String text) async {
  $.tester.widget<TextField>(_field).controller!.text = text;
  await $.tester.pump(const Duration(milliseconds: 600));
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Symbol search — open', () {
    patrolTest('opens with the field and a populated default list', ($) async {
      await openChartAndAwaitLoad($);

      await _open($);
      await waitUntilPresent($, findByKeyPrefix(_resultPrefix));

      expect(_field, findsOneWidget);
      expect(findByKeyPrefix(_resultPrefix), findsWidgets);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('tapping outside closes it and leaves the symbol alone', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      final before = _chartedId($);

      await _open($);
      await waitUntilPresent($, findByKeyPrefix(_resultPrefix));
      await closeSymbolSearch($);

      expect(_field, findsNothing);
      expect(_chartedId($), before);
    });
  });

  group('Symbol search — query', () {
    patrolTest('typing replaces the default list with matches', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      // The default list is the host's indices (INDIAVIX).
      await waitUntilPresent($, _result('INDIAVIX'));

      await _type($, 'reliance');
      await waitUntilPresent($, _result('RELIANCE'));

      expect(_result('RELIANCE'), findsOneWidget);
      expect(_result('INDIAVIX'), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('matching is case-insensitive', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);

      await _type($, 'ReLiAnCe');
      await waitUntilPresent($, _result('RELIANCE'));

      expect(_result('RELIANCE'), findsOneWidget);

      await closeSymbolSearch($);
    });

    patrolTest('a query with no match shows the empty message', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);

      await _type($, 'zzzzzz-no-such-symbol');
      await waitUntilPresent($, find.text('No symbols found'));

      expect(findByKeyPrefix(_resultPrefix), findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('clearing the query brings the default list back', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await _type($, 'zzzzzz-no-such-symbol');
      await waitUntilPresent($, find.text('No symbols found'));

      await _type($, '');
      await waitUntilPresent($, findByKeyPrefix(_resultPrefix));

      expect(find.text('No symbols found'), findsNothing);

      await closeSymbolSearch($);
    });
  });

  group('Symbol search — select', () {
    patrolTest('picking a result switches the chart and closes the sheet', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      final before = _chartedId($);
      expect(before, isNot('RELIANCE'));

      await _open($);
      await _type($, 'reliance');
      await waitUntilPresent($, _result('RELIANCE'));
      await $.tester.tap(_result('RELIANCE'));
      await $.pumpAndSettle();

      await waitUntilAbsent($, _field);
      await awaitDataReload($);

      expect(_chartedId($), 'RELIANCE');
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });

    patrolTest('the chart can be switched a second time', ($) async {
      await openChartAndAwaitLoad($);

      await _open($);
      await _type($, 'reliance');
      await waitUntilPresent($, _result('RELIANCE'));
      await $.tester.tap(_result('RELIANCE'));
      await $.pumpAndSettle();
      await waitUntilAbsent($, _field);
      await awaitDataReload($);
      expect(_chartedId($), 'RELIANCE');

      await _open($);
      await _type($, 'nifty');
      await waitUntilPresent($, _result('NIFTY'));
      await $.tester.tap(_result('NIFTY'));
      await $.pumpAndSettle();
      await waitUntilAbsent($, _field);
      await awaitDataReload($);

      expect(_chartedId($), 'NIFTY');
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });
  });
}
