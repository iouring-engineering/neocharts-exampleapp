import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Segment tabs of the symbol search popup. The example host supplies three
// (Index / Commodity / Stocks via HostCapabilities.symbolSegments); with an
// empty query the popup shows the tab bar plus the active tab's symbols, and
// typing swaps it for plain search results. Basic open/query/select flows
// live in symbol_search_test.dart.

const _resultPrefix = 'chart_symbol_search_result_';

final _field = find.byKey(Key(ChartTestKeys.symbolSearchField));

Finder _tab(String key) =>
    find.byKey(Key(ChartTestKeys.symbolSearchSegmentTab(key)));

Finder _result(String id) =>
    find.byKey(Key(ChartTestKeys.symbolSearchResultItem(id)));

String? _chartedId(PatrolIntegrationTester $) => $.tester
    .element(find.byKey(Key(ChartTestKeys.symbolSearchBtn)))
    .read<ChartBloc>()
    .state
    .symbol
    ?.id;

Future<void> _open(PatrolIntegrationTester $) async {
  await $.tester.tap(find.byKey(Key(ChartTestKeys.symbolSearchBtn)));
  await waitUntilPresent($, _field);
  await $.tester.pump(const Duration(milliseconds: 300));
}

Future<void> _selectTab(PatrolIntegrationTester $, String key) async {
  await $.tester.tap(_tab(key));
  await $.tester.pump(const Duration(milliseconds: 600));
}

Future<void> _type(PatrolIntegrationTester $, String text) async {
  $.tester.widget<TextField>(_field).controller!.text = text;
  await $.tester.pump(const Duration(milliseconds: 600));
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Symbol search — segment tabs', () {
    patrolTest('an empty query shows the Index, Commodity and Stocks tabs', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('index'));

      expect(_tab('index'), findsOneWidget);
      expect(_tab('commodity'), findsOneWidget);
      expect(_tab('stocks'), findsOneWidget);
      expect(find.text('Index'), findsWidgets);
      expect(find.text('Commodity'), findsOneWidget);
      expect(find.text('Stocks'), findsOneWidget);

      await closeSymbolSearch($);
    });

    patrolTest('the first tab (Index) is active and lists its symbols', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _open($);

      await waitUntilPresent($, _result('INDIAVIX'));

      expect(_result('INDIAVIX'), findsOneWidget);

      await closeSymbolSearch($);
    });

    patrolTest('the Commodity tab lists commodities', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('commodity'));

      await _selectTab($, 'commodity');
      await waitUntilPresent($, _result('GOLD'));

      expect(_result('GOLD'), findsOneWidget);
      expect(_result('INDIAVIX'), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('the Stocks tab lists stocks', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('stocks'));

      await _selectTab($, 'stocks');
      await waitUntilPresent($, _result('TCS'));

      expect(_result('TCS'), findsOneWidget);
      expect(_result('INDIAVIX'), findsNothing);
      expect(_result('GOLD'), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('switching back to Index restores its symbols', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('stocks'));

      await _selectTab($, 'stocks');
      await waitUntilPresent($, _result('TCS'));
      await _selectTab($, 'index');
      await waitUntilPresent($, _result('INDIAVIX'));

      expect(_result('INDIAVIX'), findsOneWidget);
      expect(_result('TCS'), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('tapping the active tab again changes nothing', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _result('INDIAVIX'));

      await _selectTab($, 'index');

      expect(_result('INDIAVIX'), findsOneWidget);

      await closeSymbolSearch($);
    });
  });

  group('Symbol search — tabs vs query', () {
    patrolTest('typing a query hides the tab bar', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('index'));

      await _type($, 'reliance');
      await waitUntilPresent($, _result('RELIANCE'));

      expect(_tab('index'), findsNothing);
      expect(_tab('commodity'), findsNothing);
      expect(_tab('stocks'), findsNothing);

      await closeSymbolSearch($);
    });

    patrolTest('clearing the query brings the tab bar back', ($) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('index'));

      await _type($, 'reliance');
      await waitUntilPresent($, _result('RELIANCE'));
      await _type($, '');
      await waitUntilPresent($, _tab('index'));

      expect(_tab('commodity'), findsOneWidget);
      expect(findByKeyPrefix(_resultPrefix), findsWidgets);

      await closeSymbolSearch($);
    });
  });

  group('Symbol search — selecting from a tab', () {
    patrolTest('picking a stock from the Stocks tab switches the chart', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _open($);
      await waitUntilPresent($, _tab('stocks'));

      await _selectTab($, 'stocks');
      await waitUntilPresent($, _result('TCS'));
      await $.tester.tap(_result('TCS'));
      await $.tester.pump(const Duration(seconds: 1));
      await waitUntilAbsent($, _field);

      expect(_chartedId($), 'TCS');
    });
  });
}
