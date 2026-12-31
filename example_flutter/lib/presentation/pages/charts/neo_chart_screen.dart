import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:neocharts_exampleapp/presentation/pages/charts/custom_drawer_buttons.dart';
import 'package:nxtchart/widgets.dart';

const _homeKey = String.fromEnvironment('NEOCHARTS_HOME_KEY');

/// The chart page over one [host], with every optional capability wired in.
class NeoChartScreen extends StatelessWidget {
  const NeoChartScreen({super.key, required this.host});

  /// Disposed by the page when it unmounts; never reuse one across opens.
  final NeoChartsRepository host;

  @override
  Widget build(BuildContext context) {
    return NeoChartPage(
      host: host,
      supportedResolutions: demoResolutions,
      nativeResolutions: host.nativeResolutions,
      oco: host,
      ott: host,
      alerts: host,
      oiAnalytics: host,
      intradayAnalytics: host,
      oiIndicator: host,
      fetchFunds: host.fetchFunds,
      fetchTopOptions: host.fetchTopOptions,
      tradeHistory: host.tradeHistory,
      symbolSegments: host.symbolSegments,
      onClose: () => Navigator.of(context).pop(),
      homeKey: _homeKey.isEmpty ? null : _homeKey,
      style: _demoStyle,
      config: const NeoChartConfig(
        tradeMarkers: true,
        replayChartEnabled: true,
      ),
      customDrawerButtons: buildDrawerButtons(context),
    );
  }
}

// Demo brand colors for both modes -- see the theming docs for all 16 tokens.
const _demoColors = NeoChartColorOverrides(
  primary: Color(0xFF7B1FA2),
  bullish: Color(0xFF26A69A),
  bearish: Color(0xFFEF5350),
);
const _demoStyle = NeoChartStyle(
  lightColors: _demoColors,
  darkColors: _demoColors,
);
