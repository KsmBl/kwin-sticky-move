# kwin-sticky-move

Windows already snap to each other when you drag one near another. This makes
them stay together: **hold the modifier (Alt by default) while dragging a
window, and every window stuck to its edges moves along with it.**

It follows the chain — if A is stuck to B and B is stuck to C, dragging A moves
all three. Release the modifier for a normal, single-window drag.

![Plain drag moves one window; holding the key drags the stuck neighbours along](doc/group-drag.svg)

Works on Wayland and X11 (KWin 6.7, tested on 6.7.4 / Arch).

## Install

```sh
./install.sh          # builds, installs, enables and loads it - no logout
./uninstall.sh        # removes it again
```

Options:

```
--modifier <key>   Alt (default), Meta, Ctrl or Shift
--tolerance <px>   how close two edges count as stuck (default 8)
--always-on        move stuck windows on every drag, no modifier at all
--no-load          install only, activate at next login
--no-hook          skip the pacman rebuild-reminder hook
```

## Settings

**System Settings → Window Management → Sticky Window Move** (or `kcmshell6
kcm_stickymove`) — the module is installed by `install.sh`:

<img src="doc/settings.png" alt="The Sticky Window Move page in System Settings" width="560">


* a switch to turn the whole thing on and off (it loads and unloads the plugin
  in the running compositor, so Apply takes effect immediately)
* the hold key: Alt, Meta, Ctrl or Shift
* "Only while the key is held" — turn it off to move stuck windows on every drag
* edge tolerance and shared-edge minimum, in pixels
* whether to follow chains of stuck windows

Everything it writes lives in `kwinrc` and is re-read the moment it changes — no
rebuild, no restart:

```ini
[StickyMove]
Modifier=Alt          # Alt | Meta | Ctrl | Shift
Tolerance=8           # px between edges that still counts as stuck
MinOverlap=1          # px the windows must share along the edge
Transitive=true       # follow the chain (A-B-C), not just direct neighbours
RequireModifier=true  # false = always drag the group
```

```sh
kwriteconfig6 --notify --file kwinrc --group StickyMove --key Tolerance 12
```

`--notify` is what makes the running compositor pick the change up at once; the
settings module instead asks KWin to reconfigure, which the plugin also listens
for.

## How it works

Window geometry on Wayland belongs to the compositor, so this is a **KWin
plugin** (`KWin::Plugin`) — the same in-process extension mechanism KWin uses
for night light, screencasting and button rebinding. Nothing in KWin is
replaced or patched; the plugin is an added file, loaded into the running
compositor over D-Bus:

```
qdbus6 org.kde.KWin /Plugins org.kde.KWin.Plugins.LoadPlugin stickymove
```

It listens to each window's `interactiveMoveResizeStarted` /`Stepped` /
`Finished` signals. On the first of those it checks the live modifier state
(`input()->keyboardModifiers()` — the reason this is a binary plugin and not a
KWin script, since scripts cannot see held modifiers), collects the stuck
windows, and records their offsets. Every step then moves the followers by the
same delta as the dragged window, so KWin's own snapping still governs where
the group lands.

Two rectangles count as stuck when opposite edges are within `Tolerance` of
each other **and** they overlap along that edge by more than `MinOverlap`, so
windows that merely touch at a corner are not dragged in.

![Stuck when edges nearly meet and share a side; not stuck when too far apart or touching only at a corner](doc/stuck-rule.svg)

Windows that are minimised, fullscreen, maximised, quick-tiled, on another
virtual desktop or activity, or not movable are never picked up as followers.

## Caveats

* A KWin plugin is ABI-tied to the compositor: its interface id carries KWin's
  version (`org.kde.kwin.PluginFactoryInterface6.7.4`). After a KWin upgrade
  the plugin **will not load** until you re-run `install.sh` — it fails safe,
  it cannot break the session. The installed pacman hook reminds you.
* Reinstalling over a loaded plugin usually needs a logout to take effect,
  because the old library stays mapped in the running compositor.
* If it ever misbehaves, it can be switched off without any file surgery:
  `kwriteconfig6 --file kwinrc --group Plugins --key stickymoveEnabled false`
  (from a TTY if need be), then log out and in.

## Files

```
doc/                     the images in this file
src/stickymove.{h,cpp}   the plugin: adjacency, modifier check, group move
src/main.cpp             KWin plugin factory
src/metadata.json        plugin id and description
src/kcm/                 System Settings module (KQuickConfigModule + QML)
  kcm.{h,cpp}            loads/saves, tells KWin to reconfigure
  *.kcfg / *.kcfgc       the settings themselves, generated into C++
  ui/main.qml            the page you see in System Settings
CMakeLists.txt           builds against the installed KWin headers + libkwin
install.sh / uninstall.sh
```

Two things are installed: `kwin/plugins/stickymove.so` (the compositor
extension) and `plasma/kcms/systemsettings/kcm_stickymove.so` (the settings
page). Neither replaces an existing file.
