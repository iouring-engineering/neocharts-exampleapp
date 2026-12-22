import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import '../helpers.dart';
import 'alerts_test_helpers.dart';

// The Enabled / Disabled status badge on each row of the alerts list:
//   - Every alert row has one badge, keyed by the alert's id, that says
//     "Enabled" (green) or "Disabled" (red) -- the colour comes from the
//     alert's own flag, so the two states look different.
//   - Alerts made through the dialog are enabled; NeoChartsRepository.
//     seedAlerts() adds disabled ones (disabled so they never trigger).
//     Ids are ALERT001, ALERT002, ... in creation order.
//   - The chart is pumped directly in portrait (the drawer tabs only exist
//     there; the demo route opens landscape), so the host can seed alerts.
//   - A created alert's trigger price is moved far from the live price so it
//     never fires mid-test (a trigger moves it to the Triggered tab and
//     raises a snackbar that stalls pumpAndSettle).

String _id(int n) => 'ALERT${n.toString().padLeft(3, '0')}';

Finder _badge(String id) =>
    find.byKey(Key(ChartTestKeys.alertListStatusBadge(id)));
Finder _item(String id) => find.byKey(Key(ChartTestKeys.alertListItem(id)));
Finder get _anyBadge => findByKeyPrefix('chart_alert_list_status_badge_');

Future<NeoChartsRepository> _openChart(PatrolIntegrationTester $) async {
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

  return host;
}

// The label inside one badge.
String _label(PatrolIntegrationTester $, String id) => $.tester
    .widget<Text>(find.descendant(of: _badge(id), matching: find.byType(Text)))
    .data!;

// The badge's fill colour.
Color? _fill(PatrolIntegrationTester $, String id) {
  final box = $.tester.widget<DecoratedBox>(_badge(id));

  return (box.decoration as BoxDecoration).color;
}

// Creates one enabled alert far above the live price, through the dialog.
Future<void> _createFarAlert(PatrolIntegrationTester $) async {
  await openCreateAlertDialog($);
  final field = fieldByKey(ChartTestKeys.alertDialogValueField);
  final live = double.parse($.tester.widget<TextField>(field).controller!.text);
  await setAlertValueField($, (live + 5000).toStringAsFixed(2));
  await tapAlertDialogSubmit($);
}

// Opens the alerts panel and waits for [id]'s row.
Future<void> _showRow(PatrolIntegrationTester $, String id) async {
  await waitUntilPresent($, _item(id));
  await $.tester.pump(const Duration(milliseconds: 500));
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Alert status badge — enabled', () {
    patrolTest('an alert created from the dialog is badged Enabled', ($) async {
      await _openChart($);
      await _createFarAlert($);

      await _showRow($, _id(1));

      expect(_badge(_id(1)), findsOneWidget);
      expect(_label($, _id(1)), 'Enabled');
    });

    patrolTest('the row sits in the Active tab with its badge', ($) async {
      await _openChart($);
      await _createFarAlert($);
      await _showRow($, _id(1));

      expect(
        find.descendant(of: _item(_id(1)), matching: _badge(_id(1))),
        findsOneWidget,
      );
      expect(find.text('Enabled'), findsOneWidget);
    });
  });

  group('Alert status badge — disabled', () {
    patrolTest('a seeded alert is badged Disabled', ($) async {
      final host = await _openChart($);
      await openAlertsPanel($);

      host.seedAlerts(1);
      await _showRow($, _id(1));

      expect(_label($, _id(1)), 'Disabled');
    });

    patrolTest('every seeded alert gets its own Disabled badge', ($) async {
      final host = await _openChart($);
      await openAlertsPanel($);

      host.seedAlerts(3);
      await _showRow($, _id(3));

      for (var n = 1; n <= 3; n++) {
        expect(_badge(_id(n)), findsOneWidget);
        expect(_label($, _id(n)), 'Disabled');
      }
      expect(_anyBadge, findsNWidgets(3));
    });
  });

  group('Alert status badge — mixed list', () {
    patrolTest('enabled and disabled alerts show different badges', ($) async {
      final host = await _openChart($);
      await _createFarAlert($);
      await _showRow($, _id(1));

      host.seedAlerts(1);
      await _showRow($, _id(2));

      expect(_label($, _id(1)), 'Enabled');
      expect(_label($, _id(2)), 'Disabled');
      expect(_fill($, _id(1)), isNot(equals(_fill($, _id(2)))));
    });

    patrolTest('the badge count matches the number of rows', ($) async {
      final host = await _openChart($);
      await _createFarAlert($);
      await _showRow($, _id(1));

      host.seedAlerts(2);
      await _showRow($, _id(3));

      expect(findByKeyPrefix('chart_alert_list_item_'), findsNWidgets(3));
      expect(_anyBadge, findsNWidgets(3));
      expect(find.text('Enabled'), findsOneWidget);
      expect(find.text('Disabled'), findsNWidgets(2));
    });

    patrolTest('two disabled badges share the same colour', ($) async {
      final host = await _openChart($);
      await openAlertsPanel($);

      host.seedAlerts(2);
      await _showRow($, _id(2));

      expect(_fill($, _id(1)), _fill($, _id(2)));
    });
  });

  group('Alert status badge — removal', () {
    patrolTest('deleting an alert removes its row and badge', ($) async {
      final host = await _openChart($);
      await openAlertsPanel($);
      host.seedAlerts(2);
      await _showRow($, _id(2));

      await $.tester.tap(
        find.byKey(Key(ChartTestKeys.alertListDeleteBtn(_id(1)))),
      );
      await $.tester.pump(const Duration(seconds: 1));

      expect(_badge(_id(1)), findsNothing);
      expect(_badge(_id(2)), findsOneWidget);
      expect(_anyBadge, findsNWidgets(1));
    });
  });
}
