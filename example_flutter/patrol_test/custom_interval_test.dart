import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Chart menu -> Intervals -> "Add custom interval":
//   - Off by default (NeoChartConfig.customIntervals = false), and the demo
//     host does not enable it, so these tests pump NeoChartPage directly
//     with the flag on instead of going through the home page.
//   - A custom interval is a value + a unit (m/h/D/W/M). Add stays disabled
//     until the value is a positive integer; an interval already offered
//     (e.g. 5 minutes) shows "already exists" and cannot be added.
//   - A supported custom interval is one the host's native resolutions can
//     build: seconds must be a multiple of a smaller native one (the demo
//     host serves 1, 5, 15, 60 minutes, 1D, 1W), so 10 minutes works.
//   - Added chips are keyed by the interval's persisted name
//     ('custom:<seconds>:<label>') and carry a remove button.
//   - The value field goes read-only under the app's numeric keypad scope,
//     so its controller is set directly (same as setField in helpers.dart).

final _addBtn = find.byKey(Key(ChartTestKeys.addCustomIntervalButton));
final _valueField = find.descendant(
  of: find.byKey(Key(ChartTestKeys.addCustomIntervalValueField)),
  matching: find.byType(TextField),
);
final _submit = find.byKey(Key(ChartTestKeys.addCustomIntervalSubmit));
final _back = find.byKey(Key(ChartTestKeys.addCustomIntervalBackBtn));
final _error = find.byKey(Key(ChartTestKeys.addCustomIntervalError));

const _ten = 'custom:600:10m';

Finder _chip(String name) => find.byKey(Key(ChartTestKeys.intervalChip(name)));
Finder _chipRemove(String name) =>
    find.byKey(Key(ChartTestKeys.intervalChipRemoveBtn(name)));

Future<void> _openWithCustomIntervals(PatrolIntegrationTester $) async {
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
        config: const NeoChartConfig(customIntervals: true),
      ),
    ),
  );
  await $.pumpAndSettle();
  await waitUntilAbsent(
    $,
    find.byKey(Key(ChartTestKeys.loadingState)),
    timeout: const Duration(seconds: 30),
  );
  await _cleanup($);
}

// A custom interval is persisted with the chart's preferences, so one added
// by an earlier test would still be there and make the next Add report
// "already exists". Remove any left over (and close the menu).
Future<void> _cleanup(PatrolIntegrationTester $) async {
  await openIntervalMenu($);
  if (_chipRemove(_ten).evaluate().isNotEmpty) {
    await $.tester.ensureVisible(_chipRemove(_ten));
    await $.pumpAndSettle();
    await $.tester.tap(_chipRemove(_ten));
    await $.pumpAndSettle();
  }
  await closeMenu($);
}

Future<void> _openAddView(PatrolIntegrationTester $) async {
  await openIntervalMenu($);
  await $.tester.ensureVisible(_addBtn.first);
  await $.pumpAndSettle();
  await $.tester.tap(_addBtn.first);
  await $.pumpAndSettle();
  await waitUntilPresent($, _valueField);
}

Future<void> _type(PatrolIntegrationTester $, String value) =>
    setField($, _valueField, value);

void main() {
  ignorePlatformSemanticsChanges();

  group('Custom interval — add view', () {
    patrolTest('is not offered unless the host enables it', ($) async {
      await openChartAndAwaitLoad($);

      await openIntervalMenu($);

      expect(_addBtn, findsNothing);

      await closeMenu($);
    });

    patrolTest('opens from the interval menu and Back returns to the list', (
      $,
    ) async {
      await _openWithCustomIntervals($);

      await _openAddView($);
      expect(_valueField, findsOneWidget);
      expect(_submit, findsOneWidget);

      await $.tester.tap(_back);
      await $.pumpAndSettle();

      expect(_valueField, findsNothing);
      expect(_addBtn, findsWidgets);

      await closeMenu($);
    });

    patrolTest('Add does nothing while the value is empty', ($) async {
      await _openWithCustomIntervals($);
      await _openAddView($);

      await $.tester.tap(_submit);
      await $.pumpAndSettle();

      // Still on the add view: the disabled button did not submit.
      expect(_valueField, findsOneWidget);
      expect(_error, findsNothing);

      await closeMenu($);
    });

    patrolTest('a zero value is rejected', ($) async {
      await _openWithCustomIntervals($);
      await _openAddView($);

      await _type($, '0');
      await $.tester.tap(_submit);
      await $.pumpAndSettle();

      expect(_valueField, findsOneWidget);

      await closeMenu($);
    });

    patrolTest('an interval that already exists shows an error', ($) async {
      await _openWithCustomIntervals($);
      await _openAddView($);

      // 5 minutes is one of the host's own intervals.
      await _type($, '5');

      expect(_error, findsOneWidget);
      await $.tester.tap(_submit);
      await $.pumpAndSettle();
      expect(_valueField, findsOneWidget);

      await closeMenu($);
    });

    patrolTest('a new value clears the error', ($) async {
      await _openWithCustomIntervals($);
      await _openAddView($);
      await _type($, '5');
      expect(_error, findsOneWidget);

      await _type($, '10');

      expect(_error, findsNothing);

      await closeMenu($);
    });
  });

  group('Custom interval — add, use, remove', () {
    patrolTest('adding 10 minutes returns to the list with a new chip', (
      $,
    ) async {
      await _openWithCustomIntervals($);
      await _openAddView($);

      await _type($, '10');
      await $.tester.tap(_submit);
      await $.pumpAndSettle();

      expect(_valueField, findsNothing);
      expect(_chip(_ten), findsOneWidget);
      expect(_chipRemove(_ten), findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await closeMenu($);
      await _cleanup($);
    });

    patrolTest('selecting the custom chip charts that interval', ($) async {
      await _openWithCustomIntervals($);
      await _openAddView($);
      await _type($, '10');
      await $.tester.tap(_submit);
      await $.pumpAndSettle();

      await tapIntervalChip($, _ten);
      await $.pumpAndSettle();
      await awaitDataReload($);

      expect(
        find.descendant(
          of: find.byKey(Key(ChartTestKeys.intervalBtn)),
          matching: find.text('10m'),
        ),
        findsOneWidget,
      );
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      // Removing the selected custom interval falls back to the default one
      // (which is persisted too), so this also cleans up after the test.
      await _cleanup($);
      await awaitDataReload($);
      expect(
        find.descendant(
          of: find.byKey(Key(ChartTestKeys.intervalBtn)),
          matching: find.text('10m'),
        ),
        findsNothing,
      );
    });

    patrolTest('removing the custom chip deletes it from the list', ($) async {
      await _openWithCustomIntervals($);
      await _openAddView($);
      await _type($, '10');
      await $.tester.tap(_submit);
      await $.pumpAndSettle();
      expect(_chip(_ten), findsOneWidget);

      await $.tester.ensureVisible(_chipRemove(_ten));
      await $.pumpAndSettle();
      await $.tester.tap(_chipRemove(_ten));
      await $.pumpAndSettle();

      expect(_chip(_ten), findsNothing);

      await closeMenu($);
    });

    patrolTest('adding the same custom interval twice shows the error', (
      $,
    ) async {
      await _openWithCustomIntervals($);
      await _openAddView($);
      await _type($, '10');
      await $.tester.tap(_submit);
      await $.pumpAndSettle();

      await $.tester.ensureVisible(_addBtn.first);
      await $.pumpAndSettle();
      await $.tester.tap(_addBtn.first);
      await $.pumpAndSettle();
      await waitUntilPresent($, _valueField);
      await _type($, '10');

      expect(_error, findsOneWidget);

      await $.tester.tap(_back);
      await $.pumpAndSettle();
      await closeMenu($);
      await _cleanup($);
    });
  });
}
