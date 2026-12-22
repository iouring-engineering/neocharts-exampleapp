import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Funds drawer tab:
//   - The tab only exists when the host supplies fetchFunds (the demo host
//     does: NeoChartsRepository.fetchFunds, a fixed total of 5,00,000 with
//     3,47,500 available and 1,52,500 used).
//   - Opening it dispatches FetchFunds, so the three rows fill in a moment
//     after the panel appears: tests wait for a value rather than assume it.
//   - Amounts are rupees in the Indian grouping with two decimals
//     (formatWithPrecision(showCurrencySymbol, applyComma)).
//   - Like P&L and Top Options there is no close button: tapping the active
//     drawer tab again closes it. The collapsed tab rail also prints a
//     "Funds" label whether or not the panel is open, so open/closed is
//     asserted on the panel's own rows, not on that label.
// It may sit past the fold of the drawer's tab strip, hence scrollTab.

const _tab = 'funds';
const _total = '₹5,00,000.00';
const _available = '₹3,47,500.00';
const _used = '₹1,52,500.00';

// The chart opens in landscape unless the host sets defaultOrientation, and
// landscape lays the drawer out as a vertical rail. The drawer helpers in
// helpers.dart (hamburger, tab strip) are written for portrait, so open the
// page directly with a portrait default. [withFunds] false leaves out the
// host's fetchFunds.
Future<void> _openChart(
  PatrolIntegrationTester $, {
  bool withFunds = true,
}) async {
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
        fetchFunds: withFunds ? host.fetchFunds : null,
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

Future<void> _open(PatrolIntegrationTester $) async {
  await openDrawerTab($, _tab, scrollTab: true);
  await waitUntilPresent($, find.text(_total));
}

Future<void> _close(PatrolIntegrationTester $) =>
    closeDrawerTab($, _tab, scrollTab: true);

void main() {
  ignorePlatformSemanticsChanges();

  group('Funds — panel', () {
    patrolTest('opens with all three rows and their captions', ($) async {
      await _openChart($);

      await _open($);

      expect(find.text('Total Balance'), findsOneWidget);
      expect(find.text('Account balance · All funds'), findsOneWidget);
      expect(find.text('Available Margin'), findsOneWidget);
      expect(find.text('Used Margin'), findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _close($);
    });

    patrolTest("shows the host's amounts in rupees with Indian grouping", (
      $,
    ) async {
      await _openChart($);

      await _open($);

      expect(find.text(_total), findsOneWidget);
      expect(find.text(_available), findsOneWidget);
      expect(find.text(_used), findsOneWidget);

      await _close($);
    });

    patrolTest('tapping the same drawer tab again closes the panel', ($) async {
      await _openChart($);
      await _open($);
      expect(find.text('Total Balance'), findsOneWidget);

      await _close($);

      expect(find.text('Total Balance'), findsNothing);
      expect(find.text(_total), findsNothing);
    });

    patrolTest('reopening shows the amounts again', ($) async {
      await _openChart($);
      await _open($);
      await _close($);

      await _open($);

      expect(find.text(_available), findsOneWidget);
      expect(find.text(_used), findsOneWidget);

      await _close($);
    });
  });

  group('Funds — host support', () {
    patrolTest('no Funds tab when the host gives no fetchFunds', ($) async {
      await _openChart($, withFunds: false);

      // Orders is always offered, so the tab strip is open for the check.
      await openDrawerTab($, 'orders');

      expect(find.byKey(Key(ChartTestKeys.drawerTab(_tab))), findsNothing);
      expect(find.byKey(Key(ChartTestKeys.drawerTab('orders'))), findsOne);

      await closeDrawerTab($, 'orders');
    });
  });
}
