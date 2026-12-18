# Macoffee

A menu bar switch that keeps a Mac awake. Universal: Apple silicon and Intel, macOS 12 or later.

## Build and run

```sh
./build.sh                 # creates dist/Macoffee.app
open dist/Macoffee.app     # add --args --on to start switched on
swift test                 # tests
```

Needs Xcode (for the universal build). The app is ad-hoc signed; copy it to /Applications to keep it.

## Use

Click the cup in the menu bar to open the controls. Right-click or Option-click it to switch on and off directly.
A filled cup means on.

- **Duration** — 15 minutes to 24 hours, or all the way right for no limit.
- **Displays** — keep them on, let them sleep, or turn them on once every 1–120 minutes.
- **Keep VPN alive** — while switched on, pings the host and sends an HTTP GET to the URL you enter,
  every 10 seconds to 1 hour. The last result is shown under the slider.

## How it works

Macoffee holds power assertions (the same mechanism as `caffeinate`) and changes no system settings,
so switching off, quitting or a crash all return the Mac to its normal sleep behaviour.
`pmset -g assertions` shows what it holds.

Closing the lid of a laptop running on battery still puts it to sleep; macOS does not let an app override that.

`scripts/make-icon.swift` regenerates `Resources/AppIcon.icns`.
