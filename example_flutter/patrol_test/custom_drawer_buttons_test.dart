import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:neocharts_exampleapp/presentation/pages/charts/custom_drawer_buttons.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Host shortcut buttons in the chart's drawer -- the "Watchlist", "News",
// "Dashboard" and "Reports" entries of the example app. The SDK has no
// watchlist of its own: a host passes NeoChartPage.customDrawerButtons and
// they are added after the built-in tabs (at most five are shown), and a tap
// calls the host's own onTap.
//   - The demo's buttons each show an "Open ..." snackbar where a real host
//     would open its own screen. Every test pumps the chart directly in
//     portrait, where the drawer opens from the hamburger, inside a Scaffold
//     of its own so the snackbar is visible. (The demo app opens landscape,
//     where its drawer entries sit partly off the left edge and a tap on one
//     never reaches it.)
// Pumps are fixed-length: the live chart keeps frames coming.

Future<void> _settle(PatrolIntegrationTester $, [int ms = 700]) =>
    $.tester.pump(Duration(milliseconds: ms));

Finder _snack(String message) => find.text(message);

Future<void> _tap(PatrolIntegrationTester $, String label) async {
  final button = find.text(label);
  await $.tester.ensureVisible(button.first);
  await _settle($, 400);
  await $.tester.tap(button.first);
  await _settle($);
}

// A chart pumped in portrait with [buttons] as the host's drawer buttons.
Future<void> _openPortrait(
  PatrolIntegrationTester $,
  List<NeoChartMenuButton> Function(BuildContext context)? buttons,
) async {
  grantAllFeatures();
  final host = NeoChartsRepository();
  await $.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => NeoChartPage(
            host: host,
            oco: host,
            alerts: host,
            oiAnalytics: host,
            intradayAnalytics: host,
            fetchFunds: host.fetchFunds,
            fetchTopOptions: host.fetchTopOptions,
            supportedResolutions: demoResolutions,
            nativeResolutions: demoResolutions,
            customDrawerButtons: buttons?.call(context),
            config: const NeoChartConfig(
              defaultOrientation: NeoChartOrientation.portrait,
            ),
          ),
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
  await tapByKeyCentre(
    $,
    ChartTestKeys.hamburgerBtn,
    localPoint: const Offset(25, 15),
  );
  await $.pumpAndSettle();
}

NeoChartMenuButton _button(String label, [VoidCallback? onTap]) =>
    NeoChartMenuButton(
      icon: const Icon(Icons.circle, size: 20),
      label: label,
      onTap: onTap ?? () {},
    );

void main() {
  ignorePlatformSemanticsChanges();

  group('Drawer buttons — the demo host', () {
    patrolTest('lists Watchlist, News, Dashboard and Reports', ($) async {
      await _openPortrait($, buildDrawerButtons);

      for (final label in ['Watchlist', 'News', 'Dashboard', 'Reports']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    patrolTest('they come in the order the host gave them', ($) async {
      await _openPortrait($, buildDrawerButtons);

      final labels = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .toList();
      final order = [
        'Watchlist',
        'News',
        'Dashboard',
        'Reports',
      ].map(labels.indexOf).toList();

      expect(order.every((i) => i >= 0), isTrue);
      expect(order, [...order]..sort());
    });

    patrolTest('they follow the built-in Analysis tab', ($) async {
      await _openPortrait($, buildDrawerButtons);

      final labels = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .toList();

      expect(labels.indexOf('Analysis'), greaterThanOrEqualTo(0));
      expect(
        labels.indexOf('Watchlist'),
        greaterThan(labels.indexOf('Analysis')),
      );
    });

    patrolTest('tapping Watchlist reports "Open watchlist"', ($) async {
      await _openPortrait($, buildDrawerButtons);

      await _tap($, 'Watchlist');

      expect(_snack('Open watchlist'), findsOneWidget);
    });

    patrolTest('tapping News reports "Open market news"', ($) async {
      await _openPortrait($, buildDrawerButtons);

      await _tap($, 'News');

      expect(_snack('Open market news'), findsOneWidget);
    });

    patrolTest('tapping Dashboard reports "Open dashboard"', ($) async {
      await _openPortrait($, buildDrawerButtons);

      await _tap($, 'Dashboard');

      expect(_snack('Open dashboard'), findsOneWidget);
    });

    patrolTest('tapping Reports reports "Open reports"', ($) async {
      await _openPortrait($, buildDrawerButtons);

      await _tap($, 'Reports');

      expect(_snack('Open reports'), findsOneWidget);
    });

    patrolTest('a second tap replaces the first message', ($) async {
      await _openPortrait($, buildDrawerButtons);

      await _tap($, 'Watchlist');
      await _tap($, 'News');
      await _settle($, 1500);

      expect(_snack('Open market news'), findsOneWidget);
      expect(_snack('Open watchlist'), findsNothing);
    });

    patrolTest('a host button leaves the chart running', ($) async {
      await _openPortrait($, buildDrawerButtons);

      await _tap($, 'Dashboard');

      // A dual-panel layout left over by an earlier test mounts two.
      expect(find.byType(ChartBody), findsWidgets);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
    });
  });

  group('Drawer buttons — host callbacks', () {
    patrolTest('a tap runs the host callback once', ($) async {
      var taps = 0;
      await _openPortrait($, (_) => [_button('Alpha', () => taps++)]);

      await _tap($, 'Alpha');

      expect(taps, 1);
    });

    patrolTest('each tap runs it again', ($) async {
      var taps = 0;
      await _openPortrait($, (_) => [_button('Alpha', () => taps++)]);

      await _tap($, 'Alpha');
      await _tap($, 'Alpha');

      expect(taps, 2);
    });

    patrolTest('each button runs its own callback', ($) async {
      final hits = <String>[];
      await _openPortrait(
        $,
        (_) => [
          _button('Alpha', () => hits.add('a')),
          _button('Beta', () => hits.add('b')),
        ],
      );

      await _tap($, 'Beta');
      await _tap($, 'Alpha');

      expect(hits, ['b', 'a']);
    });

    patrolTest('a button sits in the portrait drawer too', ($) async {
      await _openPortrait($, (_) => [_button('Alpha')]);

      expect(find.text('Alpha'), findsOneWidget);
    });
  });

  group('Drawer buttons — limits', () {
    patrolTest('no host buttons means none are listed', ($) async {
      await _openPortrait($, null);

      for (final label in ['Watchlist', 'News', 'Dashboard', 'Reports']) {
        expect(find.text(label), findsNothing);
      }
      expect(find.text('Orders'), findsWidgets);
    });

    patrolTest('only the first five of seven buttons are shown', ($) async {
      await _openPortrait(
        $,
        (_) => [for (var n = 1; n <= 7; n++) _button('Extra$n')],
      );
      // Scroll the tab strip to its end so every shown button is built.
      await $.tester.ensureVisible(find.text('Extra5'));
      await _settle($);

      for (var n = 1; n <= 5; n++) {
        expect(find.text('Extra$n'), findsOneWidget);
      }
      expect(find.text('Extra6'), findsNothing);
      expect(find.text('Extra7'), findsNothing);
    });

    patrolTest('five buttons are all shown', ($) async {
      await _openPortrait(
        $,
        (_) => [for (var n = 1; n <= 5; n++) _button('Five$n')],
      );
      await $.tester.ensureVisible(find.text('Five5'));
      await _settle($);

      for (var n = 1; n <= 5; n++) {
        expect(find.text('Five$n'), findsOneWidget);
      }
    });
  });
}
