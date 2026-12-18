# NeoCharts — iOS Example

Demonstrates the **native add-to-app** integration style: a cached Flutter engine running the
NeoCharts SDK, driven from Swift over the `neocharts/*` channels. It is a full reference host:
the core contract plus every optional capability (OCO, alerts, OI and intraday analytics, funds,
top options and close), over NIFTY, BANKNIFTY, SENSEX and RELIANCE from the shared `../mock/`
fixture.

- `NeoChartsBridge.swift`: the `neocharts/lifecycle` calls (`mount` with a theme, `unmount`), the
  `neocharts/data` handler (`init` and every data method) and the six `neocharts/<event>` push
  channels.
- `TradingState.swift`: the mock broker (orders, positions, OCO, alerts, fills, action feedback).
- `MockDataSource.swift`: per-id reads of the fixture, plus candles and ticks.

## Licence home key

Set `NEOCHARTS_HOME_KEY=<your home key>` in a local copy of the scheme, never the shared one:
Product > Scheme > Manage Schemes, duplicate `example_ios` and untick **Shared** (it lands in
`xcuserdata`, untracked), then Edit Scheme > Run > Arguments > Environment Variables. The copy
keeps the shared scheme's Flutter pre-action.

Without it the chart opens on the licence error screen.

## Run it

The app adds the SDK as a local Swift package from the SDK's `build/ios/SwiftPackages/`. Build
it first, from the SDK root:

```bash
fvm dart run melos run bundle:ios
```

Then open `example_ios.xcodeproj` and run. The shared scheme's pre-action points the package at
the build configuration (Debug, Profile or Release), and the **Flutter Assemble** build phase
rebuilds the SDK's Dart code when it changes. After adding or removing a plugin, build the
package again.

## Full guide

[iOS Quick Start](https://docs-neocharts.iouring.com/docs/quick-start/ios)
