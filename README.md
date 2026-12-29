# Decamp

Moves your open windows from one monitor to another. A free menu bar app for macOS 15 and later.

![Decamp's panel: two monitors with their open windows, and the apps on each](docs/panel.png)

[Try it in your browser](https://chuckconway.github.io/decamp/), or
[download it](https://github.com/chuckconway/decamp/releases/latest).

It's for a monitor you share with another computer. When you switch it to the other input, your Mac still
thinks it's connected, and leaves windows on a screen you can't see. Decamp shows you what's there and
brings it back.

## Use

Click the menu bar icon to see your monitors with their open windows.

- **Move everything:** click a monitor.
- **Move one app:** click its icon under the monitor, or drag the icon or one of its windows to another monitor.
- **Three or more monitors:** click what to move, then the monitor to send it to. Or just drag it there.
- **Put back** undoes the last move. Click it again to undo earlier ones.

Windows keep their size and relative position. Minimized windows move too, and full-screen windows leave
full screen, move, and go back in.

The ✕ hides the panel. **Quit Decamp** also removes the menu bar icon.

## Install

Download the zip from [Releases](https://github.com/chuckconway/decamp/releases/latest), unzip it, and move
Decamp to your Applications folder. It's signed and notarized by Apple.

The first time, click its icon and then **Open settings**, and allow Decamp there. macOS requires that for any
app that moves other apps' windows:

- **macOS 27.3 or later:** under System & App Protection Override, click **+** and choose Decamp, then
  **Override System Protections**. macOS shows five warnings about everything the permission allows.
  [Here's what Decamp does about each one](https://chuckconway.github.io/decamp/#permission). To allow less,
  click **Choose Apps**: Decamp then moves only the ones you pick, and tells you when others are left out.
- **Earlier versions:** turn Decamp on under Accessibility.

Decamp uses this to read where windows are and to move them, only while its panel is open or it's moving
something. It makes no network connections and collects nothing.

## Limits

- Only windows on the Space you're looking at can be moved. macOS doesn't show apps the others.
- A few apps don't let their windows be moved. Decamp names them when that happens.

## Build

```sh
./build.sh           # tests, then builds build/Decamp.app
./build.sh install   # also installs to /Applications and launches it
```

`swift test` runs the tests that need no permissions, as every push does. `DECAMP_LIVE_TESTS=1 swift test`
also moves real windows, belonging to a small test app, between your monitors. It needs two monitors and
Accessibility access for your terminal.

- `DecampKit` finds and moves windows, and holds the geometry behind it.
- `DecampUI` is the panel and its model.
- `Decamp` is the menu bar icon and the window the panel lives in.

To cut a release: set the version in `Resources/Info.plist` and `docs/index.html`, commit, run
`NOTARY_PROFILE=<profile> ./build.sh --release`, and attach the zip to a GitHub release tagged `v<version>`.
The product page is served from `docs/`.

## License

[MIT](LICENSE)
