# Macoffee

A menu bar switch that keeps a Mac awake. Universal: Apple silicon and Intel, macOS 12 or later.

![The Macoffee menu](web/assets/screenshot.png)

## Install

1. Download [Macoffee.dmg](https://github.com/alexbnk/MaCofee/raw/main/web/downloads/Macoffee.dmg) and open it.
2. Drag **Macoffee** onto the **Applications** folder.
3. Open Macoffee from Applications. macOS blocks the first launch because the app is not notarized:
   go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**
   (or run `xattr -dr com.apple.quarantine /Applications/Macoffee.app`).

To start it when you log in, add it under **System Settings → General → Login Items**.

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

## Known issues

- **macOS blocks the first launch.** The app is not notarized by Apple yet. See [Install](#install).
- **A MacBook still sleeps when the lid is closed,** unless it is on power with an external display connected.
  macOS does not let an app override this.
- **Choosing Sleep yourself still works.** Apple menu → Sleep, the power button and a low battery put the Mac
  to sleep even when Macoffee is on.
- **VPN keep-alive only runs while Keep Mac Awake is on.**
- **HTTPS addresses with a self-signed certificate show “no HTTP reply”.** The request still travels through
  the VPN, so the connection is kept alive.
- **Keep-alive ping is IPv4 only.** An IPv6-only host shows “no ping reply”; the HTTP request still works.
- **macOS may ask for local network access** the first time the keep-alive contacts a private address.
  Allow it, or the checks will fail.
- **“Turn displays on every…” can keep the displays on all the time** if the interval is shorter than your
  display sleep time in System Settings.
- **The shortest duration is 15 minutes.**
- **No “open at login” switch in the app yet.** Add it by hand under Login Items.
- **The Intel version has not been tested on an Intel Mac.**

## Build from source

Needs Xcode (for the universal build).

```sh
swift test                 # tests
./build.sh                 # creates dist/Macoffee.app (ad-hoc signed)
open dist/Macoffee.app     # add --args --on to start switched on
scripts/make-dmg.sh        # builds the app and web/downloads/Macoffee.dmg
```

`scripts/make-icon.swift` regenerates `Resources/AppIcon.icns`.

## Web site

[web/](web/) is the complete static site, including the DMG. Upload the folder's contents as they are.
Before the first upload, set the public address so the canonical link, social tags, structured data,
sitemap and robots.txt point to it:

```sh
scripts/set-site-url.sh https://your-domain/
```

`scripts/make-og-image.swift` regenerates the social sharing image.
