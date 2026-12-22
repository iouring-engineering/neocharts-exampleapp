import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// The chart title's underlying name:
//   - When the charted symbol is an option, the title shows the underlying's
//     name ("NIFTY 50 ") in front of the option's own label ("24 Dec 22050
//     CE"). For any other symbol the underlying text is not built at all.
//   - Despite its "Btn" key it is plain text, not a button -- only the
//     symbol label beside it is tappable (it opens the option chain).
//   - Options are charted through symbol search, which is how a user gets
//     to one in single-chart mode (searching a strike lists its CE and PE).
// Pumps are fixed-length: the live chart keeps frames coming.

const _ce = 'NIFTY24DEC2622050CE';
const _pe = 'NIFTY24DEC2622050PE';
const _underlyingKey = ChartTestKeys.chartTitleUnderlyingBtn;

final _underlying = find.byKey(const Key(_underlyingKey));
final _symbolTitle = find.byKey(Key(ChartTestKeys.chartTitleSymbolBtn));
final _chainTab = find.byKey(Key(ChartTestKeys.optionChainTypeTab('all')));

ChartState _state(PatrolIntegrationTester $) =>
    $.tester.element(_symbolTitle).read<ChartBloc>().state;

String _text(PatrolIntegrationTester $, Finder finder) =>
    $.tester.widget<Text>(finder).data!;

// Charts [id] through symbol search, typing [query] to find it.
Future<void> _chart(
  PatrolIntegrationTester $,
  String id, {
  required String query,
}) async {
  final field = find.byKey(Key(ChartTestKeys.symbolSearchField));
  await $.tester.tap(find.byKey(Key(ChartTestKeys.symbolSearchBtn)));
  await waitUntilPresent($, field);
  await $.tester.pump(const Duration(milliseconds: 300));
  $.tester.widget<TextField>(field).controller!.text = query;
  await $.tester.pump(const Duration(milliseconds: 600));
  final result = find.byKey(Key(ChartTestKeys.symbolSearchResultItem(id)));
  await waitUntilPresent($, result);
  await $.tester.tap(result);
  await waitUntilAbsent($, field);
  for (var n = 0; n < 40 && _state($).symbol?.id != id; n++) {
    await $.tester.pump(const Duration(milliseconds: 250));
  }
  await $.tester.pump(const Duration(seconds: 1));
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Chart title underlying — plain symbol', () {
    patrolTest('an index has no underlying text', ($) async {
      await openChartAndAwaitLoad($);

      expect(_underlying, findsNothing);
      expect(_symbolTitle, findsOneWidget);
    });

    patrolTest('the index title is just its name', ($) async {
      await openChartAndAwaitLoad($);

      expect(_text($, _symbolTitle), 'NIFTY 50');
    });
  });

  group('Chart title underlying — option', () {
    patrolTest('charting a call shows the underlying before the label', (
      $,
    ) async {
      await openChartAndAwaitLoad($);

      await _chart($, _ce, query: '22050');

      expect(_underlying, findsOneWidget);
      expect(_text($, _underlying), 'NIFTY 50 ');
      expect(_text($, _symbolTitle), '24 Dec 22050 CE');
    });

    patrolTest('charting a put shows its own label under the same underlying', (
      $,
    ) async {
      await openChartAndAwaitLoad($);

      await _chart($, _pe, query: '22050');

      expect(_text($, _underlying), 'NIFTY 50 ');
      expect(_text($, _symbolTitle), '24 Dec 22050 PE');
    });

    patrolTest('the text is the chart underlying name followed by a space', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _chart($, _ce, query: '22050');

      final underlying = _state($).underlying;

      expect(underlying, isNotNull);
      expect(_text($, _underlying), '${underlying!.name} ');
    });

    patrolTest('the underlying sits to the left of the label', ($) async {
      await openChartAndAwaitLoad($);
      await _chart($, _ce, query: '22050');

      final left = $.tester.getTopLeft(_underlying).dx;
      final right = $.tester.getTopLeft(_symbolTitle).dx;

      expect(left, lessThan(right));
    });

    patrolTest('switching from a call to a put keeps the underlying', (
      $,
    ) async {
      await openChartAndAwaitLoad($);
      await _chart($, _ce, query: '22050');

      await _chart($, _pe, query: '22050');

      expect(_text($, _underlying), 'NIFTY 50 ');
      expect(_text($, _symbolTitle), '24 Dec 22050 PE');
    });

    patrolTest('going back to the index removes the underlying', ($) async {
      await openChartAndAwaitLoad($);
      await _chart($, _ce, query: '22050');
      expect(_underlying, findsOneWidget);

      await _chart($, 'NIFTY', query: 'nifty 50');

      expect(_underlying, findsNothing);
      expect(_text($, _symbolTitle), 'NIFTY 50');
    });
  });

  group('Chart title underlying — taps', () {
    patrolTest('tapping the underlying text does nothing', ($) async {
      await openChartAndAwaitLoad($);
      await _chart($, _ce, query: '22050');

      await $.tester.tap(_underlying);
      await $.tester.pump(const Duration(seconds: 1));

      expect(_chainTab, findsNothing);
      expect(_state($).symbol?.id, _ce);
    });

    patrolTest('tapping the option label opens the option chain', ($) async {
      await openChartAndAwaitLoad($);
      await _chart($, _ce, query: '22050');

      await $.tester.tap(_symbolTitle);
      await waitUntilPresent($, _chainTab);

      expect(_chainTab, findsOneWidget);

      await closeOptionChain($);
    });
  });
}
