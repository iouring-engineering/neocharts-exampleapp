import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/presentation/blocs/top_options/top_options_bloc.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Top 5 Options panel content (drawer tab "Top 5"):
//   - A header ("Top 5 Options"), a CE / PE toggle and one row per option --
//     five of each side from the example host's fetchTopOptions. A row shows
//     the contract name (strike, side, expiry), its live price, Vol and OI,
//     and the change and change %.
//   - The chart is pumped directly in portrait (the drawer tabs only exist
//     there; the demo route opens landscape), which is also why the older
//     top_options_test.dart, driving the same panel in landscape, can't find
//     its content.
//   - Rows carry ChartTestKeys.topOptionRow(<symbol id>); ids end in CE or PE.

const _tab = 'topFive';
const _rowPrefix = 'chart_top_option_row_';

Finder get _rows => findByKeyPrefix(_rowPrefix);
Finder _sideTab(String side) =>
    find.byKey(Key(ChartTestKeys.topOptionsTypeTab(side)));

Future<void> _openChart(
  PatrolIntegrationTester $, {
  bool withTopOptions = true,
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
        fetchFunds: host.fetchFunds,
        fetchTopOptions: withTopOptions ? host.fetchTopOptions : null,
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
  await waitUntilPresent($, _rows);
  // Let the first ticks land.
  await $.tester.pump(const Duration(seconds: 2));
}

Future<void> _pickSide(PatrolIntegrationTester $, String side) async {
  await $.tester.tap(_sideTab(side));
  await $.tester.pump(const Duration(seconds: 2));
}

// Symbol ids of the rows currently listed.
List<String> _ids() => _rows
    .evaluate()
    .map((e) => (e.widget.key! as ValueKey<String>).value)
    .map((k) => k.substring(_rowPrefix.length))
    .toList();

// Ids the panel was given for [side], straight from its bloc. Rows are built
// lazily and a row that wraps to two lines can push the fifth one out of the
// list's build window, so how many rows are *built* varies between runs;
// the data count is the stable "five".
List<String> _listed(PatrolIntegrationTester $, String side) => $.tester
    .element(_sideTab(side))
    .read<TopOptionsBloc>()
    .state
    .topOptions[side]!
    .map((o) => o.id)
    .toList();

// Every text inside one row, in order.
List<String> _rowTexts(Finder row) => find
    .descendant(of: row, matching: find.byType(Text))
    .evaluate()
    .map((e) => (e.widget as Text).data ?? '')
    .toList();

Finder _row(String id) => find.byKey(Key('$_rowPrefix$id'));

void main() {
  ignorePlatformSemanticsChanges();

  group('Top options — panel', () {
    patrolTest('shows the header and the CE and PE toggle', ($) async {
      await _openChart($);
      await _open($);

      expect(find.text('Top 5 Options'), findsOneWidget);
      expect(_sideTab('CE'), findsOneWidget);
      expect(_sideTab('PE'), findsOneWidget);
      expect(find.text('No data available'), findsNothing);

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('tapping the drawer tab again closes it', ($) async {
      await _openChart($);
      await _open($);

      await closeDrawerTab($, _tab, scrollTab: true);

      expect(find.text('Top 5 Options'), findsNothing);
      expect(_rows, findsNothing);
    });

    patrolTest('has no Top 5 tab when the host supplies no top options', (
      $,
    ) async {
      await _openChart($, withTopOptions: false);

      await openDrawerTab($, 'orders');

      expect(find.byKey(Key(ChartTestKeys.drawerTab(_tab))), findsNothing);
    });
  });

  group('Top options — rows', () {
    patrolTest('CE lists five call options, none of them puts', ($) async {
      await _openChart($);
      await _open($);

      final ids = _ids();
      final listed = _listed($, 'CE');

      expect(listed.length, 5);
      expect(listed.every((id) => id.endsWith('CE')), isTrue);
      expect(ids, isNotEmpty);
      expect(ids.every(listed.contains), isTrue);

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('PE lists five put options, none of them calls', ($) async {
      await _openChart($);
      await _open($);

      await _pickSide($, 'PE');
      final ids = _ids();
      final listed = _listed($, 'PE');

      expect(listed.length, 5);
      expect(listed.every((id) => id.endsWith('PE')), isTrue);
      expect(ids, isNotEmpty);
      expect(ids.every(listed.contains), isTrue);

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('switching back to CE restores the call list', ($) async {
      await _openChart($);
      await _open($);
      final before = _listed($, 'CE')..sort();

      await _pickSide($, 'PE');
      await _pickSide($, 'CE');

      expect(_listed($, 'CE')..sort(), before);
      expect(_ids().every(before.contains), isTrue);

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('a row names its contract with strike, side and expiry', (
      $,
    ) async {
      await _openChart($);
      await _open($);

      final id = _ids().first;
      final name = _rowTexts(_row(id)).first;

      expect(name, startsWith('NIFTY'));
      expect(name, contains('CE'));
      expect(name, contains('2026-12-24'));

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('a row shows Vol and OI', ($) async {
      await _openChart($);
      await _open($);

      for (final id in _ids()) {
        final texts = _rowTexts(_row(id));
        expect(texts, contains('Vol: '));
        expect(texts, contains('OI: '));
      }

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('a row shows a live price once ticks arrive', ($) async {
      await _openChart($);
      await _open($);

      for (final id in _ids()) {
        // [name, price, 'Vol: ', ...]
        final price = double.tryParse(_rowTexts(_row(id))[1]);
        expect(price, isNotNull, reason: '$id price');
        expect(price, greaterThan(0), reason: '$id price');
      }

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('a row ends with its change and change percent', ($) async {
      await _openChart($);
      await _open($);

      final texts = _rowTexts(_row(_ids().first));

      expect(texts.last, matches(RegExp(r'^ \(-?[\d.]+%\)$')));
      expect(double.tryParse(texts[texts.length - 2]), isNotNull);

      await closeDrawerTab($, _tab, scrollTab: true);
    });

    patrolTest('PE rows differ from CE rows', ($) async {
      await _openChart($);
      await _open($);
      final calls = _ids().toSet();

      await _pickSide($, 'PE');

      expect(_ids().toSet().intersection(calls), isEmpty);

      await closeDrawerTab($, _tab, scrollTab: true);
    });
  });
}
