import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/chart_indicator.dart';
import 'package:nxtchart/src/presentation/widgets/custom_stepper_field.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Indicator settings dialog, exercised on SMA (a moving average: one
// "Length" counter, plus source, colour and thickness):
//   - Open the chart menu, add SMA, close the menu (its barrier covers the
//     legend), tap the legend row to expand it, then the gear icon. In
//     portrait the dialog is a bottom sheet with a bin icon, the inputs and
//     a Done button; dismissing the sheet abandons the edit.
//   - The legend names an average with the period it computes with, so
//     SMA(9) becomes SMA(11) once Length 11 is applied.
//   - Settings are persisted per indicator instance and outlive a test, so
//     every test starts without SMA and any test that applies a different
//     length puts it back to 9.
// Pumps are fixed-length rather than pumpAndSettle: the plotted indicator
// and the sheet's focus handling can keep frames coming.

final _sma = ChartIndicator.sma.key;
final _legendRow = find.byKey(Key(ChartTestKeys.legendRow(_sma)));
final _gear = find.descendant(
  of: _legendRow,
  matching: find.byIcon(Icons.settings_outlined),
);
final _deleteBtn = find.byKey(Key(ChartTestKeys.indicatorSettingsDeleteBtn));
final _done = find.text('Done');
final _stepper = find.byType(CustomStepperField);
final _plus = find.descendant(of: _stepper, matching: find.byIcon(Icons.add));
final _minus = find.descendant(
  of: _stepper,
  matching: find.byIcon(Icons.remove),
);

Future<void> _settle(PatrolIntegrationTester $) =>
    $.tester.pump(const Duration(milliseconds: 600));

Future<void> _tap(PatrolIntegrationTester $, Finder finder) async {
  await $.tester.ensureVisible(finder.first);
  await _settle($);
  await $.tester.tap(finder.first);
  await _settle($);
}

// Taps the barrier (the top-left corner is never under the sheet).
Future<void> _dismiss(PatrolIntegrationTester $) async {
  await $.tester.tapAt(const Offset(10, 10));
  await _settle($);
}

// The legend row stays expanded after the dialog closes, and a tap on an
// expanded row collapses it again, so only tap it when it is collapsed.
Future<void> _expandLegend(PatrolIntegrationTester $) async {
  final toggle = find.byKey(Key(ChartTestKeys.legendToggleBtn(_sma)));
  if (toggle.evaluate().isNotEmpty) return;
  await _tap($, _legendRow);
}

Future<void> _removeSmaIfPresent(PatrolIntegrationTester $) async {
  if (_legendRow.evaluate().isEmpty) return;
  await _expandLegend($);
  await _tap($, find.byKey(Key(ChartTestKeys.legendDeleteBtn(_sma))));
}

Future<void> _addSma(PatrolIntegrationTester $) async {
  await openIndicatorMenu($);
  await $(Key(ChartTestKeys.indicatorTabOverlay)).tap();
  await _settle($);
  await tapIndicatorRow($, ChartIndicator.sma);
  await closeMenu($);
}

Future<void> _openFresh(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await _removeSmaIfPresent($);
  await _addSma($);
}

Future<void> _openSettings(PatrolIntegrationTester $) async {
  await _expandLegend($);
  await _tap($, _gear);
  await waitUntilPresent($, _done);
}

String _lengthText(PatrolIntegrationTester $) => $.tester
    .widget<TextField>(
      find.descendant(of: _stepper, matching: find.byType(TextField)),
    )
    .controller!
    .text;

void main() {
  ignorePlatformSemanticsChanges();

  group('Indicator settings — dialog', () {
    patrolTest('opens from the legend with its inputs, bin and Done', (
      $,
    ) async {
      await _openFresh($);

      await _openSettings($);

      expect(find.text('Length'), findsOneWidget);
      expect(_stepper, findsOneWidget);
      expect(_deleteBtn, findsOneWidget);
      expect(_done, findsOneWidget);
      // SMA's default length.
      expect(_lengthText($), '9');

      await _dismiss($);
      await _removeSmaIfPresent($);
    });

    patrolTest('dismissing without Done keeps the old length', ($) async {
      await _openFresh($);
      await _openSettings($);

      await _tap($, _plus);
      expect(_lengthText($), '10');
      await _dismiss($);

      expect(_done, findsNothing);
      expect(find.text('SMA(9)'), findsOneWidget);
      expect(find.text('SMA(10)'), findsNothing);

      await _removeSmaIfPresent($);
    });

    patrolTest('the length cannot go below 1', ($) async {
      await _openFresh($);
      await _openSettings($);

      for (var n = 0; n < 12; n++) {
        await $.tester.tap(_minus.first);
        await $.tester.pump(const Duration(milliseconds: 100));
      }

      expect(_lengthText($), '1');

      await _dismiss($);
      await _removeSmaIfPresent($);
    });
  });

  group('Indicator settings — apply', () {
    patrolTest('Done applies the new length to the legend, and it sticks', (
      $,
    ) async {
      await _openFresh($);
      await _openSettings($);

      await _tap($, _plus);
      await _tap($, _plus);
      expect(_lengthText($), '11');
      await _tap($, _done);

      expect(_done, findsNothing);
      expect(find.text('SMA(11)'), findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      // Reopening shows the saved value; put the default back.
      await _openSettings($);
      expect(_lengthText($), '11');
      await _tap($, _minus);
      await _tap($, _minus);
      await _tap($, _done);
      expect(find.text('SMA(9)'), findsOneWidget);

      await _removeSmaIfPresent($);
    });
  });

  group('Indicator settings — delete', () {
    patrolTest('the bin removes the indicator and closes the dialog', (
      $,
    ) async {
      await _openFresh($);
      await _openSettings($);

      await _tap($, _deleteBtn);

      expect(_done, findsNothing);
      expect(_legendRow, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });
  });
}
