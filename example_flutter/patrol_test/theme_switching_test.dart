import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/extensions/context_x.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Light and dark theming. The SDK has no theme toggle of its own: the host
// decides, through NeoChartPage.style (brightness, per-mode colour overrides)
// or, when style is null or has no brightness, the ambient Theme's brightness.
//   - The tests pump the chart directly with a host that owns a
//     ValueNotifier<NeoChartStyle?>, so they can change the style while the
//     chart is running -- the same thing a host does when its user flips its
//     own dark-mode switch -- and an ambient theme of their own choosing.
//   - They read the result from the theme in force inside the chart: its
//     brightness, and the SDK palette (primary, surface, bullish...).
// Pumps are fixed-length: the live chart keeps frames coming.

const _teal = Color(0xFF00A98F);
const _orange = Color(0xFFFF7A00);
const _purple = Color(0xFF6A1B9A);

class _Mounted {
  _Mounted(this.style);
  final ValueNotifier<NeoChartStyle?> style;
}

// Pumps the chart under a host theme of [ambient] brightness (and optional
// [hostPrimary]) with [style] as NeoChartPage.style.
Future<_Mounted> _mount(
  PatrolIntegrationTester $, {
  NeoChartStyle? style,
  Brightness ambient = Brightness.light,
  Color? hostPrimary,
}) async {
  grantAllFeatures();
  final host = NeoChartsRepository();
  final styleNotifier = ValueNotifier<NeoChartStyle?>(style);
  addTearDown(styleNotifier.dispose);
  await $.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        brightness: ambient,
        colorScheme: hostPrimary == null
            ? null
            : ColorScheme.fromSeed(
                seedColor: hostPrimary,
                brightness: ambient,
              ).copyWith(primary: hostPrimary),
      ),
      home: ValueListenableBuilder<NeoChartStyle?>(
        valueListenable: styleNotifier,
        builder: (_, current, _) => NeoChartPage(
          host: host,
          oco: host,
          alerts: host,
          oiAnalytics: host,
          intradayAnalytics: host,
          fetchFunds: host.fetchFunds,
          fetchTopOptions: host.fetchTopOptions,
          supportedResolutions: demoResolutions,
          nativeResolutions: demoResolutions,
          style: current,
          config: const NeoChartConfig(
            defaultOrientation: NeoChartOrientation.portrait,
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

  return _Mounted(styleNotifier);
}

BuildContext _ctx(PatrolIntegrationTester $) =>
    $.tester.element(find.byType(ChartBody).first);

Brightness _brightness(PatrolIntegrationTester $) =>
    Theme.of(_ctx($)).brightness;

Color _primary(PatrolIntegrationTester $) => _ctx($).themex.palette.primary;
Color _surface(PatrolIntegrationTester $) => _ctx($).themex.palette.surface;
Color _bullish(PatrolIntegrationTester $) => _ctx($).themex.palette.bullish;

Future<void> _setStyle(
  PatrolIntegrationTester $,
  _Mounted mounted,
  NeoChartStyle? style,
) async {
  mounted.style.value = style;
  await $.tester.pump(const Duration(milliseconds: 1200));
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Theme — brightness', () {
    patrolTest('style brightness dark gives the dark theme', ($) async {
      await _mount($, style: const NeoChartStyle(brightness: Brightness.dark));

      expect(_brightness($), Brightness.dark);
    });

    patrolTest('style brightness light gives the light theme', ($) async {
      await _mount($, style: const NeoChartStyle(brightness: Brightness.light));

      expect(_brightness($), Brightness.light);
    });

    patrolTest('with no style it follows a dark host theme', ($) async {
      await _mount($, ambient: Brightness.dark);

      expect(_brightness($), Brightness.dark);
    });

    patrolTest('with no style it follows a light host theme', ($) async {
      await _mount($);

      expect(_brightness($), Brightness.light);
    });

    patrolTest('a style brightness wins over the host theme', ($) async {
      await _mount(
        $,
        ambient: Brightness.dark,
        style: const NeoChartStyle(brightness: Brightness.light),
      );

      expect(_brightness($), Brightness.light);
    });

    patrolTest('a style without brightness still follows the host', ($) async {
      await _mount(
        $,
        ambient: Brightness.dark,
        style: const NeoChartStyle(
          lightColors: NeoChartColorOverrides(primary: _teal),
        ),
      );

      expect(_brightness($), Brightness.dark);
    });
  });

  group('Theme — palette', () {
    patrolTest('light and dark use different surface colours', ($) async {
      final mounted = await _mount(
        $,
        style: const NeoChartStyle(brightness: Brightness.light),
      );
      final light = _surface($);

      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(brightness: Brightness.dark),
      );

      expect(_surface($), isNot(light));
    });

    patrolTest('a light primary override is used in light mode', ($) async {
      await _mount(
        $,
        style: const NeoChartStyle(
          brightness: Brightness.light,
          lightColors: NeoChartColorOverrides(primary: _teal),
        ),
      );

      expect(_primary($), _teal);
    });

    patrolTest('a dark primary override is used in dark mode', ($) async {
      await _mount(
        $,
        style: const NeoChartStyle(
          brightness: Brightness.dark,
          darkColors: NeoChartColorOverrides(primary: _orange),
        ),
      );

      expect(_primary($), _orange);
    });

    patrolTest('the other mode override is left unused', ($) async {
      await _mount(
        $,
        style: const NeoChartStyle(
          brightness: Brightness.light,
          lightColors: NeoChartColorOverrides(primary: _teal),
          darkColors: NeoChartColorOverrides(primary: _orange),
        ),
      );

      expect(_primary($), _teal);
      expect(_primary($), isNot(_orange));
    });

    patrolTest('with no override primary comes from the host theme', ($) async {
      await _mount($, hostPrimary: _purple);

      expect(_primary($), _purple);
    });

    patrolTest('a bullish override replaces the built-in up colour', ($) async {
      final mounted = await _mount(
        $,
        style: const NeoChartStyle(brightness: Brightness.light),
      );
      final builtIn = _bullish($);

      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(
          brightness: Brightness.light,
          lightColors: NeoChartColorOverrides(bullish: _orange),
        ),
      );

      expect(_bullish($), _orange);
      expect(_bullish($), isNot(builtIn));
    });
  });

  group('Theme — switching while running', () {
    patrolTest('flipping light to dark changes the theme in place', ($) async {
      final mounted = await _mount(
        $,
        style: const NeoChartStyle(brightness: Brightness.light),
      );
      expect(_brightness($), Brightness.light);

      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(brightness: Brightness.dark),
      );

      expect(_brightness($), Brightness.dark);
    });

    patrolTest('flipping back restores the light palette', ($) async {
      final mounted = await _mount(
        $,
        style: const NeoChartStyle(brightness: Brightness.light),
      );
      final surface = _surface($);

      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(brightness: Brightness.dark),
      );
      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(brightness: Brightness.light),
      );

      expect(_brightness($), Brightness.light);
      expect(_surface($), surface);
    });

    patrolTest('the chart is not reloaded by a theme change', ($) async {
      final mounted = await _mount(
        $,
        style: const NeoChartStyle(brightness: Brightness.light),
      );
      final bloc = $.tester
          .element(find.byType(ChartBody).first)
          .read<ChartBloc>();
      final symbol = bloc.state.symbol?.id;

      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(brightness: Brightness.dark),
      );

      expect(find.byType(ChartBody), findsOneWidget);
      expect($(Key(ChartTestKeys.loadingState)), findsNothing);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);
      expect(
        $.tester
            .element(find.byType(ChartBody).first)
            .read<ChartBloc>()
            .state
            .symbol
            ?.id,
        symbol,
      );
    });

    patrolTest('a primary override applies on the next flip', ($) async {
      final mounted = await _mount(
        $,
        style: const NeoChartStyle(brightness: Brightness.light),
      );
      final builtIn = _primary($);

      await _setStyle(
        $,
        mounted,
        const NeoChartStyle(
          brightness: Brightness.light,
          lightColors: NeoChartColorOverrides(primary: _teal),
        ),
      );

      expect(_primary($), _teal);
      expect(_primary($), isNot(builtIn));
    });

    patrolTest('clearing the style goes back to the host theme', ($) async {
      final mounted = await _mount(
        $,
        ambient: Brightness.light,
        style: const NeoChartStyle(brightness: Brightness.dark),
      );
      expect(_brightness($), Brightness.dark);

      await _setStyle($, mounted, null);

      expect(_brightness($), Brightness.light);
    });
  });
}
