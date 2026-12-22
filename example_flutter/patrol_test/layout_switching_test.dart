import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/presentation/pages/chart_view.dart';
import 'package:nxtchart/src/presentation/pages/scalper_view.dart';
import 'package:nxtchart/src/presentation/widgets/chart_menu/single_chart_prompt.dart';
import 'package:nxtchart/src/presentation/widgets/custom_switch.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Chart menu -> Layout tab:
//   - The app starts on singleChart. The Layout tab lists every layout the
//     licence and the symbol allow: indexCallPut and callPut only appear
//     once the charted symbol's option chain resolves (scalperAvailable),
//     so tests wait for those rows rather than assume them.
//   - Every pick closes the hosting menu.
//   - singleChart builds a ChartView; both dual-panel layouts
//     (indexCallPut/callPut) build a ScalperView instead. menuToggleBtn is
//     no signal: it matches two widgets in every layout.
//   - Going dual-panel -> singleChart asks which pane's symbol to keep
//     (SingleChartPrompt); dismissing it changes nothing.
//   - "Sync charts / Crosshair" is a CustomSwitch below the layout rows.
// chart_type_switching_test.dart and order_preferences_test.dart only use
// selectChartLayout() to reach the dual-panel layout; this file asserts the
// layout feature itself.

final _toggle = find.byKey(Key(ChartTestKeys.menuToggleBtn));
final _prompt = find.byType(SingleChartPrompt);
final _single = find.byType(ChartView);
final _dual = find.byType(ScalperView);

Finder _row(String layout) => find.byKey(Key(ChartTestKeys.layoutRow(layout)));

Future<void> _openLayoutTab(PatrolIntegrationTester $) async {
  await $.tester.tap(_toggle.first);
  await $.pumpAndSettle();
  await $.tester.tap(find.byKey(Key(ChartTestKeys.menuRailLayout)));
  await $.pumpAndSettle();
  // The scalper layouts appear once the option chain resolves.
  await waitUntilPresent($, _row('indexCallPut'));
}

Future<void> _pick(PatrolIntegrationTester $, String layout) async {
  final row = _row(layout);
  await $.tester.ensureVisible(row);
  await $.pumpAndSettle();
  await $.tester.tap(row);
  await $.pumpAndSettle();
}

Future<void> _goDual(PatrolIntegrationTester $, String layout) async {
  await _openLayoutTab($);
  await _pick($, layout);
  await waitUntilAbsent($, _row(layout));
  await waitUntilPresent($, _dual);
}

// The chosen layout is a persisted preference that outlives a test (the app
// session and its storage carry on), so every test starts from, and leaves,
// the single chart layout -- going through the real "which pane" prompt.
Future<void> _resetToSingle(PatrolIntegrationTester $) async {
  if (_dual.evaluate().isEmpty) return;
  await _openLayoutTab($);
  await _pick($, 'singleChart');
  await waitUntilPresent($, _prompt);
  await $.tester.tap(
    find.descendant(of: _prompt, matching: find.byType(InkWell)).first,
  );
  await $.pumpAndSettle();
  await waitUntilPresent($, _single);
}

Future<void> _open(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await _resetToSingle($);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Layout — menu', () {
    patrolTest('lists single chart and both option layouts', ($) async {
      await _open($);

      await _openLayoutTab($);

      expect(_row('singleChart'), findsOneWidget);
      expect(_row('indexCallPut'), findsOneWidget);
      expect(_row('callPut'), findsOneWidget);
      expect(
        find.byKey(Key(ChartTestKeys.layoutSyncCrosshair)),
        findsOneWidget,
      );

      await closeMenu($);
    });

    patrolTest('starts on the single chart layout', ($) async {
      await _open($);

      expect(_single, findsOneWidget);
      expect(_dual, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });
  });

  group('Layout — switching', () {
    patrolTest('Index + Call + Put mounts two panels and closes the menu', (
      $,
    ) async {
      await _open($);

      await _openLayoutTab($);
      await _pick($, 'indexCallPut');

      // Every pick closes the hosting menu.
      expect(_row('indexCallPut'), findsNothing);
      await waitUntilPresent($, _dual);
      expect(_dual, findsOneWidget);
      expect(_single, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _resetToSingle($);
    });

    patrolTest('Call + Put mounts two panels', ($) async {
      await _open($);

      await _goDual($, 'callPut');

      expect(_dual, findsOneWidget);
      expect(_single, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _resetToSingle($);
    });

    patrolTest('switching between the two dual layouts keeps two panels', (
      $,
    ) async {
      await _open($);
      await _goDual($, 'indexCallPut');

      await _openLayoutTab($);
      await _pick($, 'callPut');
      await waitUntilAbsent($, _row('callPut'));
      await $.pumpAndSettle();

      expect(_dual, findsOneWidget);
      expect(_single, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _resetToSingle($);
    });
  });

  group('Layout — back to single chart', () {
    patrolTest('asks which pane to keep, and picking one shows one panel', (
      $,
    ) async {
      await _open($);
      await _goDual($, 'indexCallPut');

      await _openLayoutTab($);
      await _pick($, 'singleChart');

      expect(_prompt, findsOneWidget);
      await $.tester.tap(
        find.descendant(of: _prompt, matching: find.byType(InkWell)).first,
      );
      await $.pumpAndSettle();
      await waitUntilPresent($, _single);

      expect(_prompt, findsNothing);
      expect(_single, findsOneWidget);
      expect(_dual, findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });

    patrolTest('cancelling the prompt keeps the dual-panel layout', ($) async {
      await _open($);
      await _goDual($, 'indexCallPut');

      await _openLayoutTab($);
      await _pick($, 'singleChart');
      expect(_prompt, findsOneWidget);
      await $.tester.tap(
        find.descendant(of: _prompt, matching: find.text('Cancel')),
      );
      await $.pumpAndSettle();

      expect(_prompt, findsNothing);
      // A dismissed prompt changes nothing -- and leaves the menu open.
      await closeMenu($);
      expect(_dual, findsOneWidget);
      expect(_single, findsNothing);

      await _resetToSingle($);
    });
  });

  group('Layout — sync crosshair', () {
    patrolTest('the switch toggles on and back off', ($) async {
      await _open($);
      await _openLayoutTab($);

      final sync = find.byKey(Key(ChartTestKeys.layoutSyncCrosshair));
      final initial = $.tester.widget<CustomSwitch>(sync).value;

      await $.tester.ensureVisible(sync);
      await $.tester.tap(sync);
      await $.pumpAndSettle();
      expect($.tester.widget<CustomSwitch>(sync).value, !initial);

      await $.tester.tap(sync);
      await $.pumpAndSettle();
      expect($.tester.widget<CustomSwitch>(sync).value, initial);

      await closeMenu($);
    });
  });
}
