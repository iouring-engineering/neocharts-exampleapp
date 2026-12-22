import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/enums/analysis_tab_types.dart';
import 'package:nxtchart/src/extensions/string_x.dart';
import 'package:nxtchart/src/presentation/blocs/analysis/analysis_bloc.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import '../helpers.dart';

// The expiry dropdowns of the OI Analysis and OI Change analysis tabs:
//   - Each tab has its own dropdown (its own key and its own selected expiry
//     in the analysis bloc) fed from the same list of expiries; the trigger
//     shows the selected one, formatted, and opening it lists one option per
//     expiry, keyed by the expiry date string.
//   - Picking an option closes the list, makes it the tab's selected expiry
//     and refetches that tab's data.
//   - The chart is pumped directly in portrait (the drawer tabs only exist
//     there) with the analytics capability the Analysis tab needs.
// Pumps are fixed-length: the live chart keeps frames coming.

const _oiAnalysisTrigger = ChartTestKeys.oiAnalysisExpiryDropdown;
const _oiChangeTrigger = ChartTestKeys.oiChangeExpiryDropdown;
const _oiAnalysisPrefix = 'chart_oi_analysis_expiry_option_';
const _oiChangePrefix = 'chart_oi_change_expiry_option_';

Future<void> _settle(PatrolIntegrationTester $, [int ms = 800]) =>
    $.tester.pump(Duration(milliseconds: ms));

Future<void> _openChart(PatrolIntegrationTester $) async {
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
}

Future<void> _goToTab(PatrolIntegrationTester $, AnalysisTabTypes tab) async {
  final finder = find.byKey(Key(ChartTestKeys.analysisTab(tab.name)));
  await $.tester.ensureVisible(finder);
  await _settle($, 500);
  await $.tester.tap(finder);
  await _settle($, 1200);
}

// Opens the Analysis drawer tab on [tab].
Future<void> _open(PatrolIntegrationTester $, AnalysisTabTypes tab) async {
  await _openChart($);
  await openDrawerTab($, 'analysis', scrollTab: true);
  await waitUntilPresent(
    $,
    find.byKey(Key(ChartTestKeys.analysisTab(tab.name))),
  );
  await _goToTab($, tab);
  final trigger = tab == AnalysisTabTypes.oiAnalysis
      ? _oiAnalysisTrigger
      : _oiChangeTrigger;
  await waitUntilPresent($, find.byKey(Key(trigger)));
  await _settle($);
}

AnalysisBloc _bloc(PatrolIntegrationTester $, String triggerKey) =>
    $.tester.element(find.byKey(Key(triggerKey))).read<AnalysisBloc>();

// The expiry keys the analysis bloc offers.
List<String> _expiries(PatrolIntegrationTester $, String triggerKey) =>
    _bloc($, triggerKey).state.oiAnalysisExpiries.map((e) => e.key).toList();

// The text on a dropdown trigger.
String _label(PatrolIntegrationTester $, String triggerKey) => $.tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(Key(triggerKey)),
        matching: find.byType(Text),
      ),
    )
    .data!;

Future<void> _openList(PatrolIntegrationTester $, String triggerKey) async {
  await $.tester.tap(find.byKey(Key(triggerKey)));
  await _settle($);
}

Finder _options(String prefix) => findByKeyPrefix(prefix);

List<String> _optionKeys(String prefix) =>
    _options(prefix)
        .evaluate()
        .map((e) => (e.widget.key! as ValueKey<String>).value)
        .map((k) => k.substring(prefix.length))
        .toList();

// The panel's own close button only exists in some layouts; the drawer tab
// toggles the panel shut in all of them.
Future<void> _close(PatrolIntegrationTester $) async {
  final closeBtn = find.byKey(Key(ChartTestKeys.analysisCloseBtn));
  if (closeBtn.evaluate().isNotEmpty) {
    await $.tester.tap(closeBtn);
    await $.pumpAndSettle();

    return;
  }
  await closeDrawerTab($, 'analysis', scrollTab: true);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('OI Analysis expiry — dropdown', () {
    patrolTest('the dropdown shows once the expiries have loaded', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);

      expect(find.byKey(Key(_oiAnalysisTrigger)), findsOneWidget);
      expect(_expiries($, _oiAnalysisTrigger), isNotEmpty);

      await _close($);
    });

    patrolTest('the trigger shows the first expiry, formatted', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);

      final first = _expiries($, _oiAnalysisTrigger).first;

      expect(_label($, _oiAnalysisTrigger), first.formatExpiry());

      await _close($);
    });

    patrolTest('opening it lists one option per expiry', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);

      await _openList($, _oiAnalysisTrigger);

      expect(
        _optionKeys(_oiAnalysisPrefix),
        unorderedEquals(_expiries($, _oiAnalysisTrigger)),
      );

      await _close($);
    });

    patrolTest('each option reads as its formatted expiry', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);
      await _openList($, _oiAnalysisTrigger);

      for (final expiry in _optionKeys(_oiAnalysisPrefix)) {
        expect(
          find.descendant(
            of: find.byKey(Key('$_oiAnalysisPrefix$expiry')),
            matching: find.text(expiry.formatExpiry()),
          ),
          findsOneWidget,
        );
      }

      await _close($);
    });
  });

  group('OI Analysis expiry — picking', () {
    patrolTest('picking an option closes the list', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);
      await _openList($, _oiAnalysisTrigger);

      await $.tester.tap(_options(_oiAnalysisPrefix).last);
      await _settle($);

      expect(_options(_oiAnalysisPrefix), findsNothing);

      await _close($);
    });

    patrolTest('the picked expiry becomes the selected one', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);
      await _openList($, _oiAnalysisTrigger);
      final picked = _optionKeys(_oiAnalysisPrefix).last;

      await $.tester.tap(find.byKey(Key('$_oiAnalysisPrefix$picked')));
      await _settle($);

      expect(
        _bloc($, _oiAnalysisTrigger).state.oiAnalysisSelectedExpiry,
        picked,
      );
      expect(_label($, _oiAnalysisTrigger), picked.formatExpiry());

      await _close($);
    });

    patrolTest('picking refetches the chart data for that expiry', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);
      await _openList($, _oiAnalysisTrigger);

      await $.tester.tap(_options(_oiAnalysisPrefix).last);
      for (var n = 0; n < 40; n++) {
        final snap = _bloc($, _oiAnalysisTrigger).state.oiAnalysisSnapshot;
        if (snap.calls.isNotEmpty || snap.puts.isNotEmpty) break;
        await $.tester.pump(const Duration(milliseconds: 250));
      }

      final snap = _bloc($, _oiAnalysisTrigger).state.oiAnalysisSnapshot;
      expect(snap.calls.isNotEmpty || snap.puts.isNotEmpty, isTrue);
      expect(find.text('No data available'), findsNothing);

      await _close($);
    });

    patrolTest('the selection survives a trip to another tab', ($) async {
      await _open($, AnalysisTabTypes.oiAnalysis);
      await _openList($, _oiAnalysisTrigger);
      final picked = _optionKeys(_oiAnalysisPrefix).last;
      await $.tester.tap(find.byKey(Key('$_oiAnalysisPrefix$picked')));
      await _settle($);

      await _goToTab($, AnalysisTabTypes.oiChange);
      await _goToTab($, AnalysisTabTypes.oiAnalysis);

      expect(
        _bloc($, _oiAnalysisTrigger).state.oiAnalysisSelectedExpiry,
        picked,
      );

      await _close($);
    });
  });

  group('OI Change expiry — dropdown and picking', () {
    patrolTest('the OI Change tab has its own dropdown', ($) async {
      await _open($, AnalysisTabTypes.oiChange);

      expect(find.byKey(Key(_oiChangeTrigger)), findsOneWidget);
      expect(find.byKey(Key(_oiAnalysisTrigger)), findsNothing);

      await _close($);
    });

    patrolTest('opening it lists one option per expiry', ($) async {
      await _open($, AnalysisTabTypes.oiChange);

      await _openList($, _oiChangeTrigger);

      expect(
        _optionKeys(_oiChangePrefix),
        unorderedEquals(_expiries($, _oiChangeTrigger)),
      );

      await _close($);
    });

    patrolTest('picking an option closes the list and selects it', ($) async {
      await _open($, AnalysisTabTypes.oiChange);
      await _openList($, _oiChangeTrigger);
      final picked = _optionKeys(_oiChangePrefix).last;

      await $.tester.tap(find.byKey(Key('$_oiChangePrefix$picked')));
      await _settle($);

      expect(_options(_oiChangePrefix), findsNothing);
      expect(_bloc($, _oiChangeTrigger).state.oiChangeSelectedExpiry, picked);
      expect(_label($, _oiChangeTrigger), picked.formatExpiry());

      await _close($);
    });

    patrolTest('picking here does not change the OI Analysis expiry', (
      $,
    ) async {
      await _open($, AnalysisTabTypes.oiChange);
      final before = _bloc($, _oiChangeTrigger).state.oiAnalysisSelectedExpiry;
      await _openList($, _oiChangeTrigger);

      await $.tester.tap(_options(_oiChangePrefix).last);
      await _settle($);

      expect(_bloc($, _oiChangeTrigger).state.oiAnalysisSelectedExpiry, before);

      await _close($);
    });
  });
}
