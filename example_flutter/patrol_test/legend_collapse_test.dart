import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/chart_indicator.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// The overlay legend's collapse button (top-left of the main panel):
//   - It sits above the legend rows and only exists while at least one
//     overlay indicator is active (here SMA and EMA).
//   - Tapping it hides every row and rotates the arrow; tapping again shows
//     them. The state belongs to the legend layer, so it survives adding or
//     removing an indicator while collapsed.
//   - Active indicators are persisted and outlive a test, so each test
//     starts by removing any SMA/EMA left behind and ends by removing what
//     it added. Pumps are fixed-length (the plotted indicator keeps frames
//     coming, which can stall pumpAndSettle).

final _sma = ChartIndicator.sma.key;
final _ema = ChartIndicator.ema.key;

final _collapseBtn = find.byKey(Key(ChartTestKeys.legendCollapseBtn));
Finder _row(String key) => find.byKey(Key(ChartTestKeys.legendRow(key)));
Finder _delete(String key) =>
    find.byKey(Key(ChartTestKeys.legendDeleteBtn(key)));
Finder _toggle(String key) =>
    find.byKey(Key(ChartTestKeys.legendToggleBtn(key)));

Future<void> _settle(PatrolIntegrationTester $) =>
    $.tester.pump(const Duration(milliseconds: 600));

Future<void> _tap(PatrolIntegrationTester $, Finder finder) async {
  await $.tester.ensureVisible(finder.first);
  await _settle($);
  await $.tester.tap(finder.first);
  await _settle($);
}

// The legend must be expanded for its rows to exist.
Future<void> _ensureLegendOpen(PatrolIntegrationTester $) async {
  if (_collapseBtn.evaluate().isNotEmpty &&
      _row(_sma).evaluate().isEmpty &&
      _row(_ema).evaluate().isEmpty) {
    await _tap($, _collapseBtn);
  }
}

// Removes one indicator through its legend row (tap to expand, then bin).
Future<void> _remove(PatrolIntegrationTester $, String key) async {
  await _ensureLegendOpen($);
  if (_row(key).evaluate().isEmpty) return;
  if (_toggle(key).evaluate().isEmpty) await _tap($, _row(key));
  await _tap($, _delete(key));
}

Future<void> _removeAll(PatrolIntegrationTester $) async {
  await _remove($, _sma);
  await _remove($, _ema);
}

Future<void> _add(PatrolIntegrationTester $, ChartIndicator indicator) async {
  await openIndicatorMenu($);
  await $(Key(ChartTestKeys.indicatorTabOverlay)).tap();
  await _settle($);
  await tapIndicatorRow($, indicator);
  await closeMenu($);
  await _settle($);
}

Future<void> _openFresh(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await _removeAll($);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Legend collapse — button', () {
    patrolTest('is absent while no overlay indicator is active', ($) async {
      await _openFresh($);

      expect(_collapseBtn, findsNothing);
    });

    patrolTest('appears with the legend row once an overlay is added', (
      $,
    ) async {
      await _openFresh($);

      await _add($, ChartIndicator.sma);

      expect(_collapseBtn, findsOneWidget);
      expect(_row(_sma), findsOneWidget);

      await _removeAll($);
    });

    patrolTest('is removed with the last overlay indicator', ($) async {
      await _openFresh($);
      await _add($, ChartIndicator.sma);

      await _remove($, _sma);

      expect(_collapseBtn, findsNothing);
      expect(_row(_sma), findsNothing);
    });
  });

  group('Legend collapse — toggling', () {
    patrolTest('tapping the button hides the legend rows', ($) async {
      await _openFresh($);
      await _add($, ChartIndicator.sma);

      await _tap($, _collapseBtn);

      expect(_row(_sma), findsNothing);
      expect(_collapseBtn, findsOneWidget);

      await _removeAll($);
    });

    patrolTest('tapping it again shows the rows again', ($) async {
      await _openFresh($);
      await _add($, ChartIndicator.sma);

      await _tap($, _collapseBtn);
      await _tap($, _collapseBtn);

      expect(_row(_sma), findsOneWidget);

      await _removeAll($);
    });

    patrolTest('collapsing hides every overlay row at once', ($) async {
      await _openFresh($);
      await _add($, ChartIndicator.sma);
      await _add($, ChartIndicator.ema);
      expect(_row(_sma), findsOneWidget);
      expect(_row(_ema), findsOneWidget);

      await _tap($, _collapseBtn);

      expect(_row(_sma), findsNothing);
      expect(_row(_ema), findsNothing);

      await _tap($, _collapseBtn);

      expect(_row(_sma), findsOneWidget);
      expect(_row(_ema), findsOneWidget);

      await _removeAll($);
    });

    patrolTest(
      'a collapsed legend stays collapsed when another overlay is added',
      ($) async {
        await _openFresh($);
        await _add($, ChartIndicator.sma);
        await _tap($, _collapseBtn);

        await _add($, ChartIndicator.ema);

        expect(_row(_sma), findsNothing);
        expect(_row(_ema), findsNothing);

        await _tap($, _collapseBtn);

        expect(_row(_sma), findsOneWidget);
        expect(_row(_ema), findsOneWidget);

        await _removeAll($);
      },
    );
  });
}
