# Backlog: Retrocore Desktop, the standalone emulator

A desktop app that runs Retrocore's machines outside VS Code, with the same machine pane, drives and display
options, so the shared model in [machine files](MachineFiles.md) and [saving media](MediaPersistence.md) is proven
by a second host before it is built into both.

**Status:** proposed 2026-11-14; the [spike](#phase-0-the-spike) is built and passes on Windows, with 60 Hz pacing still
to check on a local display, and [phase 2](#phase-2-the-views-as-the-extension-has-them)'s views are built, ahead of
phase 1's library. "Retrocore Desktop" is a working name. The [decisions](#decisions-agreed-2026-11-14) were agreed on
2026-11-14. On 2026-12-11, [phase 1](#phase-1-the-shared-host-library)'s library was made the next step, before machine
files' first phase, and AppleSharp was to be retired ([decided](#decided-2026-12-11)), which was done on 2026-12-13;
the library, `Retrocore.Hosting`, was built on 2026-12-13. [Phase 3](#phase-3-machine-files-and-media)'s machine files
were built on 2026-12-15.

## Why

The plans for machine files and media assume two hosts, VS Code and a standalone emulator, sharing machines, settings,
the recovery journal and the history. When this was proposed, the standalone emulator was AppleSharp, since retired:
an SDL window for the Apple II alone, with its own settings and its own way of writing disks back. A second host that
runs every machine, and looks and works like the extension's views, tests those plans where they are weakest: two
processes on one history, machines opened outside VS Code, settings kept in step, and the UI's prompts without VS
Code's dialogs.

## What there is

| Piece | What the desktop app can use |
| --- | --- |
| `IDebugTarget` ([IDebugTarget.cs](../../src/Retrocore.Hosting/IDebugTarget.cs)) | Every machine behind one interface: `Processor` (its CPU's `StepCycle`, registers and memory), `ClockHertz`, `Displays` (each with `Render` for RGBA pixels and its `Monitors`), `Audio` (each output's `Take` for 16-bit PCM), `Input` (`Key` and the rest of the keyboard), `Reset`, `Devices` (installed devices, `Hardware` rows, `DeviceAction`, cards, and each machine's own requests such as `apple2/sound`) |
| `OffMachine.Build` | Builds any machine from a launch configuration, as a launch does |
| `MachineConfiguration` | Captures and restores cards and media |
| The display panel ([display.ts](../../extension/src/display.ts)) | What the panel offers: speed, sound and volume, fast disk, scale, screen (monitor), beam overlay, each machine's keys (Ctrl, Reset, Esc, Open Apple and so on), paste, the BASIC program, and the key map per machine |
| The Machine and Drives views ([devices.ts](../../extension/src/devices.ts)) | The machine's row, its settings, its hardware slot by slot, and its drives with their media, head and activity |

What both hosts need is in a library, `Retrocore.Hosting` ([phase 1](#phase-1-the-shared-host-library)), which the
debug host's executable, `Retrocore.Debug`, and Retrocore Desktop both reference, so neither depends on the other's
internals. Its types are internal, visible to the two hosts, the tests and the performance tests.

## The technology

- **Avalonia 12** for the window, the panes, the trees and the status bar, with compiled bindings only, no XAML
  loaded at run time, as its [Native AOT guidance](https://docs.avaloniaui.net/docs/deployment/native-aot) asks. The
  controls are Avalonia's own, and AvaloniaEdit where the image explorer edits text.
- **The screen** is a control that draws the machine's latest frame with Skia on the GPU: the frame's pixels are
  copied into a bitmap the control owns, and drawn scaled, sharp (whole pixels), fitted, or in the shape a
  period monitor gave it, with or without scan lines and a color tube's mask, which Skia runtime effects draw.
  A tube's curve can come later the same way; composite color is the machines' own **Screen** choice.
  If pacing or latency falls short, the fallback is Avalonia's
  `OpenGlControlBase`, which uses ANGLE over Direct3D on Windows.
- **SDL3** for audio and game controllers, as the debug host already uses it; Avalonia owns the window.
- **Native AOT** on win-x64, linux-x64 and osx-arm64. Windows is built and tested first; the others follow once the
  spike passes there.
- **AppleSharp stayed**, as the minimal SDL emulator for the Apple II, until it was decided on 2026-12-11 to retire it
  ([decided](#decided-2026-12-11)); it was removed on 2026-12-13.

## The window

Like VS Code: an activity bar on the left, a side pane that collapses, the machine's screen filling the rest, and a
status bar across the whole bottom. Unlike VS Code, the pane opens over the screen rather than beside it, so opening,
closing or dragging it never moves or resizes the machine's picture.

```text
┌───┬───────────────────────────────┬───────────────────────────────────────────────────────┐
│ 🖥 │Apple IIe      (stop) (restart)│                                                       │
│   │Enhanced · running      ☆  ... │                                                       │
│ ⚙ │───────────────────────────────│                                                       │
│   │DISKS, TAPES AND CARTRIDGES    │                                                       │
│   │▣ dos33.dsk          eject ... │                    machine's screen                   │
│   │   Drive 1 · slot 6            │                                                       │
│   │▫ Empty                      + │                                                       │
│   │   Drive 2 · slot 6            │                                                       │
│   │EXPANSIONS                   + │                                                       │
│   │  Disk II  slot 6         trash│                                                       │
│   │  Mockingboard  slot 4    trash│                                                       │
│   │BUILT IN  processor, memory    │                                                       │
├───┴───────────────────────────────┴───────────────────────────────────────────────────────┤
│ ● Apple IIe · running · 1.02 MHz · 60 fps   Drive 1: reading       stop  1×  sound  keys │
└───────────────────────────────────────────────────────────────────────────────────────────┘
```

- **The activity bar** has, from the top, the machine icon (the same small computer as the extension's) for the shown machine and the library
  icon for the **Machine Library**, whose title row has a magnifying glass for [Go To](../Libraries.md#go-to). Those two
  open their views in the side pane, as VS Code's activity bar does; clicking the open view's icon collapses the pane. The
  same library with a floppy disk opens the [media library](../Libraries.md#in-the-media-library), a window of its own, and
  a gear at the bottom opens the settings.
- **The machine's drives** are in the activity bar too, under the media library's icon and a thin divider: a 5¼-inch, 3½-inch or
  8-inch floppy or a cassette, each over the few characters the machine's commands name the
  drive by, such as `S6,D1`, or its number, unless it is the only one and has none. A click opens the drive in the side
  pane, and a second closes it; an image dropped on one goes in that drive, without the question a drop elsewhere on the window asks, and one the drive doesn't take can't be dropped
  there; a right-click has everything the drive's row in the pane has. An empty drive is fainter than the other icons, and
  one that reads, writes or seeks has its row's colour. Four show at most, and the rest are in the pane, as hard disks are.
  A tape drive shows when the machine has no floppy drive, or while a tape is in it.
- **A drive's pane** has the title or file name of what is in it, its library, file and whether it changed, and one row
  of buttons: New Disk, Open File, Open from Media Library, Eject, Save Image, Write Protect, Explore Files, Show History
  and, when the drive's menu has anything else, More; a tape drive has its keys under them. They keep their places, and
  one with nothing to do is dim and says why. A dot by the name marks a changed disk. Below are **Info**, what the
  library says of the disk and what it holds; **Same Title**, the title's other disks; and **Suggested**: what the
  machine's drives held lately, then the libraries' disks for the machine, with a search of all of them. A click on a
  row inserts it. Open from Media Library lists the titles that the drive takes, to insert one. A drive's row in the
  Machine view opens to the same.
- **The machine's printers** are below its drives, when one with paper is connected: a click opens the window with its
  paper, and a right-click has what the printer's row in the pane has. The icon is faint while the
  machine is off. Two show at most.
- **The Machine Library** is the view the app opens with. **Open a Disk or Game**, **New Machine** (the machine
  picker, for a new quick start) and **Open Machine File** are at its top, above three sections:
  - **Recent**: the machines opened last, the last first: the quick starts, which are not saved yet, and ten others;
  - **Starred**: the starred machines from Recent and Saved;
  - **Saved**: the machines in the data folder, or, when there is more than one data folder, one group per folder.

  A machine that isn't saved (a quick start) has a dot after its name, as an unsaved editor tab does, and a save
  action for **Save as Machine...**; the Machine view has the dot beside the name, and the action in
  the **...** menu. Choosing a machine in the library shows it,
  off, and switches the pane to the Machine view.
- **Starting.** Nothing starts by itself. A plain launch opens the library, with the last machine set up behind it,
  off; a machine file or `--machine` opens the Machine view with that machine off. `--start` starts it as well. A
  smoke run or tour starts its machine, as before.
- **The side pane**'s Machine view starts with the machine: its icon, name and state, Start or Stop, Restart, the star,
  and a **...** menu. Below are sections by what they are for, each of which collapses, as VS Code's views do:
  - **Disks, Tapes and Cartridges**: the drives, recorders and cartridge ports with what is in them, each opening to
    the buttons and lists of a drive's pane, with the same insert, eject, lock and save actions as the extension's
    Drives view. An empty drive's menu has the ways to fill it: **Insert a Disk...**, what it held last (**Insert game.dsk Again**), remembered by
    machine and drive in local data's `desktop.json`, and **New Blank Disk...**, which makes a formatted disk of a system
    the machine runs, as the image explorer's New Image does, or one of the drive's own blanks. None is offered where no
    disk made would do: a 13-sector Disk II, a 2040, a Dragon, or a Model I without a doubler;
  - **Expansions**: what was added to the machine: cards, cartridges that add hardware, and devices on its ports. Its
    **+** asks which device, then where it goes when there is more than one place;
  - **Built In**: what the machine came with, its settings and its ROMs, closed until it is opened.

  What can change only while the machine is off, such as a cartridge, has the same buttons dimmed while it runs, with a
  tooltip that says to stop it.

  The pane opens over the screen, partly transparent (95% opaque unless changed, so the machine shows faintly
  through it), with a shadow along its edge. It is as wide as its contents need, within the window, so nothing is cut off; dragging its edge
  sets a width of the user's own, and double-clicking the edge fits it to its contents again.
- **The status bar** runs the whole width: the machine and its state, its speed and frame rate, the busy drive, and
  on the right buttons to start, stop and restart it, its speed, sound (with mute) and display, each opening a small panel,
  and full screen, and what shows a setting or opens a window: the keyboard joystick, the 128's display and
  locking keys, and an Altair's or IMSAI's front panel. The keyboard icon opens the machine's keys over the bar: what
  the person's keyboard does in it, a key to a line, and buttons for the keys a PC's keyboard lacks, such as the 64's
  Restore, and for reset. A click elsewhere or Esc closes it.
- **The screen** takes the keyboard when clicked or when the pane is closed, and gives it back with Ctrl+Shift+E (to
  the pane, as in VS Code) or a click in the pane. Paste types text into the machine, as the panel's Paste does.
- **Go To** (Ctrl+Shift+P, also while the screen has the keyboard) finds [machines, titles and
  images](../Libraries.md#go-to).
- **Light and dark.** The window follows the system's light or dark mode by default, and changes with it while open.
  **Settings → Appearance → Theme** picks Follow System, Light or Dark. The colours are VS Code's Light Modern and
  Dark Modern, so the window reads as the editor beside it does; Avalonia's own controls follow the same variant.
- **Zoom.** The window's controls, including the message and buttons shown when the machine is off, zoom to
  50, 75, 100, 125, 150, 175, 200, 250 or 300%:
  - Ctrl+= (or Ctrl++) zooms in, Ctrl+- zooms out and Ctrl+0 goes back to 100%, whenever the screen does not have the
    keyboard: while it does, those keys go to the machine;
  - Ctrl with the mouse wheel always zooms, anywhere in the window and even while the screen has the keyboard, as no
    machine takes the wheel;
  - **Settings → Appearance → Zoom** is a drop-down of those sizes, which also takes any other from 50 to 300%
    typed in it. The keys and the wheel go from a typed one to the next of the list.
  - Menus, tooltips and drop-down lists are as large as what they open from. On Windows 11 the system rounds
    their corners, as the low-latency swap chain has no transparency for them to draw their own.
  - The media library and the image explorer have the same zoom, with their dialogs and notifications; the keys and the
    wheel in any of the windows change all.

  **Sharp keeps the picture's whole-pixel size independent of UI zoom. Fit always shows the complete picture**
  inside the actual space left by the activity bar and status bar, preserving its aspect ratio as the window or
  UI zoom changes. Sharp enforces a minimum window size for its first whole-pixel step; if the desktop cannot
  accommodate that size, Sharp clips rather than using fractional scaling. **Authentic** is the shape a monitor of
  the machine's time gave the picture, as large as fits with each scan line a whole number of screen pixels tall, once
  there is room for two, and dots even to within half a pixel. With room for one but not two, where lines would blend, it
  is Sharp's size if that fits. The shape comes (`PictureShape`) from the dot clock of a machine that keeps a television's
  time: a dot is 0.75 as wide as tall on an NTSC 64, 0.94 on a PAL one, and 0.86 for each of an Apple's 280. That of one
  with a monitor of its own comes from what the monitor's documents give or have it adjusted to. It is the default. A
  shader draws it (`PictureDrawing`), or the CPU where Skia does not take the shader (`PictureScaler`). The choice is
  kept in the settings, and `--scale` sets it.
  **Effect** in the same panel draws the picture's scan lines, with any of the three (`PictureShaders`): the scale's own picture
  darkened between lines, less so where it is bright, and nowhere spread, so text stays as crisp. Lines are brightened
  by what the dark takes, as far as their color has room, so only bright colors look dimmer: white keeps about 89% of
  its light. Two bright colors within about 12% of each other's light can so change places. It is off unless chosen,
  for each kind of machine, needs two pixels to a line, and is left out where Skia does not take the shader;
  `--scanlines` chooses it. How dark it gets is by eye, as no document gives it.
  **Mask**, below it for the machines with color screens, draws a color tube's phosphors, with or without scan lines:
  **Aperture grille**'s stripes or **Shadow mask**'s dots. Each pixel shows more of one or two of red, green and blue
  and less of the rest, so that a triad has the picture's color and light; bright colors have less room, so the mask is fainter
  there and white keeps about 87% of its light, and two bright colors of different hues within about 13% of each
  other's light can change places. A triad is a whole number of pixels, two or more and about 600 to a
  picture, and fits a whole number of times in a dot that is whole pixels where one is near that size (`PictureMaskShape`), so
  the mask makes no moiré with the display's pixels. Where dots are not whole pixels, as in Fit, narrow ones differ in
  tint, in a faint repeating pattern. It is left out where a dot is under two pixels wide and on a monochrome screen, is
  off unless chosen, and is kept for each kind of machine; `--mask grille` or `--mask shadow` chooses it.
  **Persistence** there is made on the CPU, in the machine's own frame before it is scaled (`PictureAfterglow`), so it works
  with every scale and with the scan lines, and Copy Picture has it. **Steady** shows a dot that has gone back and forth
  between two colors for six frames as the mix of their light, as the eye sees sprites that take turns; one that flickers
  every third frame, or moves as it flickers, stays as it is. **Short** and **Long** do the same, and let what goes dark
  fade: a P1 phosphor's 24 ms to a tenth of its light, or a P39's 150 ms, by the decay table and curve in Hewlett-Packard's
  Application Note 115. Only a dot that flickers is ever dimmer than without it, and a brighter color fades over a
  dimmer one as over black, so still text is as it was. No document found says which phosphor each
  machine's monitor had, or gives an amber's, so the choice is the user's, for each kind of machine, and off at first;
  `--persistence none|steady|short|long` sets it. An interlaced picture has both its fields in every frame, so its rows
  don't fade between them. While it is on, the picture is taken once in each of the machine's frames
  (`IDisplay.FramesPerSecond`), up to normal speed; sped up, only those shown are, and nothing is mixed. The 128's
  80 columns don't say their rate, and are taken 60 times a second.
  For the Model 100, the Tandy 102 and the STacy on its own panel, whose pictures have no scan lines, **Effect** has
  **LCD** instead (`LiquidCrystal`): the gaps between the panel's dots, each kept to its dot's last pixel or two so
  the dots stay sharp, a **Contrast** slider in place of the machine's dial, and dots that take 150 ms to darken or
  clear, or on the STacy, whose dots are blue on white, 80, so a moving cursor or scrolling text trails. The gaps need
  two pixels to a dot and the shader; the rest shows without them. It is off unless chosen, and `--lcd` chooses it.
  The STacy's own panel has no **Screen** choice. The side pane overlays the picture, so opening or resizing it
  does not change any mode's sizing. The pane keeps its width, scrolling when its zoomed contents need more.
- **Settings** are a view of their own: the gear at the bottom of the activity bar switches the side pane to them, as
  VS Code's activity bar switches views. Appearance has the theme, the zoom and a **Pane opacity** slider (50% to
  100%) for how much of the machine shows through the pane. They are kept in Retrocore's roaming `settings.json`
  ([machine files](MachineFiles.md#settings-and-locations)) under `desktop`, apart from VS Code's own theme and zoom.

## Phases

### Phase 0: the spike

A first build in `src/Retrocore.Desktop`, to prove the technology before the rest:
- the window with the activity bar, the collapsible pane with its three sections (read-only lists where the
  extension has actions) and the status bar;
- the screen, drawing frames from the main display's `Render` at the display's rate, sharp or fitted;
- keys typed into the machine through `Key`, with the display panel's key map;
- sound through SDL3 from the main audio output's `Take`. At normal speed the player buffers 40 ms of machine
  audio before starting playback and makes small playback-rate corrections (at most 0.5%) to hold it there, without
  changing the machine's clock. If the queue exceeds 250 ms after a device stall, playback clears and primes again
  rather than leaving sound far behind the picture;
- a machine built with `OffMachine.Build` from a launch configuration, or the Apple IIe by default;
- `--startup-report`, which follows ordinary startup and exits after the first display callback (or first machine
  picture with `--start`). Its timestamps are cumulative milliseconds from process start. To measure with isolated
  settings and machine files, set `RETROCORE_LOCAL_DATA`, `RETROCORE_SETTINGS` and `RETROCORE_DATA_FOLDER`.
- `--smoke-seconds n`, which runs for n seconds after settling, prints frame times, emulated speed, audio underruns,
  gate waits, published-frame age, queued audio and GC/memory statistics, and exits.

It passes when, on Windows:
1. **AOT:** `dotnet publish -r win-x64 -p:PublishAot=true` succeeds with no trimming or AOT warnings, and the app
   starts; size and start time are recorded.
2. **Pacing:** at 60 Hz the app draws 60 frames a second with a 99th-percentile frame time under 20 ms, and the
   machine keeps its clock.
3. **Keys:** typing at the screen reaches the machine, and focus moves between the screen and the pane.
4. **Sound:** the speaker plays without underruns while frames draw.

#### Results, 2026-11-14, on Windows

The spike is in [src/Retrocore.Desktop](../../src/Retrocore.Desktop), and passes on Windows, with one check open:

| Check | Result |
| --- | --- |
| AOT | `dotnet publish -r win-x64` succeeds with no trimming or AOT warnings. The app is 24.9 MB, 47.6 MB with Skia, HarfBuzz, ANGLE and SDL3. Its first frame comes about 165 ms after start, against 1,130 ms for the JIT build. |
| Pacing | Frames keep to the display's rate, with a p99 frame time within 0.7 ms of the median over three ten-second runs, and the machine keeps its clock (1.000×). The PC tested drives a 32 Hz remote display, so **60 Hz is still to be checked** on a local display. Avalonia's default composition and its low-latency DXGI swap chain pace the same here (`--composition`). |
| Keys | `PRINT 6*7` typed through the same path as the keyboard prints `42` on the Apple IIe; the TRS-80's key map and 4 by 3 picture work too. |
| Sound | The Apple IIe's speaker plays through SDL3 with no underruns, once each stream starts with 40 ms of silence. |
| Theme | Light Modern and Dark Modern, from `Palette` resources that follow the application's theme variant; the Fluent controls follow it too. Settings → Appearance → Theme switches it while running. |
| Speed | `--benchmark 3` measures without the window. With no debugger attached the host runs the machine through the debug target's `RunCycles`, which skips the per-cycle tracking only a debugger shows (the call stack, BASIC and fetch tracking) and clears the call stack after; the benchmark checks that it ends where stepping does, in cycle count, program counter, memory and picture, for all eight machines. At Max the host runs whole 4 ms slices and never sleeps, and keeps 99% of `RunCycles`' speed: the Apple IIe 36× (24× when stepped as a debugger steps), the Apple-1 64×, the Apple III 27×, the TRS-80 Models I, II and III 41×, 4.7× and 27×, the CoCo 25× and the Altair 49×. In the window the Apple IIe runs 35.6× at Max with frames still at the display's rate. Before, Max ran 4 ms of the machine's time and then slept for a millisecond, which lasts as long as 15.6 ms at Windows' default timer resolution: 0.25× without the window and about 2× with it. The window's calls into the machine step in between slices, so they wait no more than one. |
| Fast disk | A DOS 3.3 disk built by `tools/DosDisk` boots on the Apple IIe with its drive done 0.3 s after start with Fast disk on, against 5.2 s with it off (`--fast-drives on\|off`), and the machine is back at 1.000× after, with no sound underruns. |
| Zoom | With the screen holding the keyboard, Ctrl and one wheel notch over the screen zoom the chrome to 120% (125% since 2026-12-24), and Ctrl+= then goes to the machine, leaving the zoom alone. The picture measures 560 by 384 at 100%, at 173%, and after zooming with the wheel while running. |

Not yet tried: following the system's theme as it changes while the app is open, and the settings file being
written (smoke runs neither read nor write it, so they measure the same each time).

What the spike turned up:
- One line of the debug host ([DebugSession.BasicThread.cs](../../src/Retrocore.Debug/DebugSession.BasicThread.cs))
  used `JsonArray`'s generic `Add<T>` through a collection expression, which Native AOT cannot compile; it is fixed,
  which also matters for the debug host's own AOT build.
- An AOT app cannot reference the debug host's executable unless the SDK's self-contained check is turned off,
  which the spike does until phase 1's library. (Phase 1's library replaced that reference, and the check is on again,
  2026-12-13.)
- Linking needs `vswhere.exe` on the PATH (`C:\Program Files (x86)\Microsoft Visual Studio\Installer`), which a plain
  Git Bash does not have.
- The display panel's per-machine aspect (280 by 192 for the Apples, 4 by 3 for the others) is what the screen needs,
  not a rule from the picture's size.

### Phase 1: the shared host library

Phase 2 came first (decided 2026-11-14), so progress on the views shows sooner; the library follows it.

`Retrocore.Hosting`, holding what both hosts need: building and running a machine, its frames, audio and keys, its
devices and hardware actions, the machine configuration, and local data, the recovery journal and the media history.
`Retrocore.Debug` and Retrocore Desktop both use it, and it gives the tests and the performance tests the internals
`Retrocore.Debug` gives them today.
Done when the debug host's tests pass on it unchanged, the desktop app no longer sees `Retrocore.Debug`'s internals,
and the PGO profile has been assessed, and refreshed and validated if it no longer matches.

It came first ([decided 2026-12-11](#decided-2026-12-11)), before [machine files](MachineFiles.md#phases)' first phase,
which put Retrocore's places (`RetrocorePlaces` and `Locations`) in it (built 2026-12-14). It moves the
machine-running code that Retrocore Desktop's `MachineHost` loop calls, a hot path, into another assembly, and the
profile names methods by their assembly, so it needs the PGO assessment
[AGENTS.md](../../AGENTS.md#native-aot-pgo-maintenance) asks for, and likely a refreshed profile.

#### Results, 2026-12-13

`src/Retrocore.Hosting` holds the machines behind `IDebugTarget` with their steppers, call stacks and SDK modules,
`OffMachine`, `MachineConfiguration`, the media actions, `LocalData`, the recovery journal and the media history, and
the SDK's sources, which ship beside both hosts from it. The files moved unchanged and keep the `Retrocore.Debug`
namespace. `Retrocore.Debug` keeps the debug adapter (`DebugSession`), the language server, the commands and project
builds. Three of `DebugSession`'s statics moved beside what they are about: `BbcPound` is `BbcDebugTarget.Pound`,
`MediaHistoryRequest` is `MediaActions.HistoryRequest`, and `WithAnswer` is `MediaActions.WithAnswer`.

Note (2026-12-13): a follow-up moved the library's code into the `Retrocore.Hosting` namespace (and
`Retrocore.Hosting.Project`); what stayed in the debug host keeps `Retrocore.Debug`. The profile, whose entries name
the namespace, was retrained on it
([the ledger](CoreOptimization.md#the-desktops-profile-retrained-after-the-shared-host-librarys-namespace-2026-12-13)).

Retrocore Desktop references the library rather than the debug host's executable, and its output no longer has
`Retrocore.Debug.dll`. The library's types are internal, visible to both hosts, the tests and the performance tests.
The debug host's tests pass on it with no test changed. The profile was stale, since its entries named the moved
methods in `Retrocore.Debug`, and was retrained: the IIe's `StepCycle` is 30% faster than with the shipped profile, the
Model I 49% and the CoCo 15%, the PET 2% slower, and the rest within noise
([the ledger](CoreOptimization.md#the-desktops-profile-retrained-after-the-shared-host-library-2026-12-13)).

### Phase 2: the views as the extension has them

The Machine, Drives and Display and Sound sections with their actions: switching machines, cards, inserting and
ejecting, locks, speed, sound, screen, and the status bar's keys. Done when everything the extension's views and
panel do while a machine runs can be done here.

#### Results, 2026-11-14, on Windows

The side pane draws as VS Code draws its views, in Light Modern and Dark Modern's own colours (each the theme's, or
VS Code's default where the theme leaves one out), with VS Code's Codicon font (0.0.45, CC BY 4.0, in
`src/Retrocore.Desktop/Assets` with its license):

- **The tree**: rows 22 pixels tall, chevrons, icons, the description at 70% after the label, the active and inactive
  selection and the focus outline, the row's actions while it is under the pointer or selected, check boxes for a
  card's switches, context menus, Markdown tooltips as VS Code's hovers draw them, and the arrow keys, Enter, Space and
  Shift+F10 as VS Code's lists take them.
- **The icons**: the program, its title bar and its taskbar button have an old monitor with lines of text
  (`Assets/app.ico`, which `tools/New-DesktopIcon.ps1` draws on whole pixels at each size, so that it is sharp). The
  media library's title bar has the icon of the button that opens it, and the image explorer's a folder with a disk, in the theme's color (`TitleIcon`).
- **The sections**: headers in capitals with their actions on hover, an ellipsis menu, a count badge (the disks'
  section counts disks changed and not saved, as the extension's badge does) and a message line (what of the saved
  cards and media could not be put back). The library and the settings have VS Code's 35 pixel title.
- **The machine picker** (`MachinePicker`), which New Machine and Start Machine share in place of the
  extension's quick pick, as the catalog outgrew one list: the groups on the left, by maker or family (Apple, IBM PC,
  Color Computer), with **Recent** (the machine shown and those opened last) first, and the chosen group's
  machines on the right, each with its processor and memory. It opens on Recent once that has two machines, and until then on the shown machine's group. The versions of
  a machine, such as the enhanced and original IIe, are buttons on one row (under it in a narrow or zoomed window),
  and the selected one's full description is at the bottom. The search takes nicknames and words in any order,
  whatever their punctuation (`c64`, `mac plus`, `trs80 level 1`). Among the groups' machines Up and Down go on from
  one group to the next, and Tab and Page Up and Page Down go by group; in what a search found, the arrows and page
  keys go by rows. Left and Right choose a version. `MachineDirectory` has the groups, summaries and nicknames, and
  tests check that it has every machine of the catalog and the groups of the extension's quick picks (`machineGroups`).
- **VS Code's own widgets**: the quick pick (a setting's values, and cards, until 2026-12-23), the modal dialog (Save over
  an image, Remove with disks in the drives, Reset Saved Machine), and error and information notifications at the bottom
  right.

What the extension's views and panel do, the desktop app does, with the extension's words, icons and tooltips:

| Extension | Retrocore Desktop |
| --- | --- |
| The Machine view: the machine with its model and state, its settings, its hardware slot by slot, the BASIC program's summary, and Switch to Another Machine while off | The same rows but the last, from the same `HardwareRow`s and catalog; the machine's icon is the extension's, lit while it runs |
| Switch Machine, the off machine's settings (changed while off, keeping the cards and media added, as `changesFrom` does), Start This Machine, Start Machine, Reset Saved Machine | The same, but for Switch Machine, whose place the Machine Library takes, with the catalog ported from `machines.ts`; the machine starts, stops and restarts from the buttons beside its name and in the status bar (the debug toolbar's in VS Code); Start Machine starts it with a disk, a tape, a cartridge or an executable ([phase 3](#phase-3-machine-files-and-media)) |
| Add Card and Remove Card, a card's switches as check boxes | **Add an Expansion** and Remove, through `HardwareAction`, with the cards `hardware.ts` offers and the machine's settings that add hardware |
| The Drives view: controllers, drives with their summary, details and activity colours, Insert Media, Record to, Eject, Write Protect, Allow Writes, Save to Its Image, Save Disk As, Revert to Image, the **Ejected** rows (Save, Save Disk As, Insert Again, Discard), and Undo after a discard, a revert or Insert Again; while the machine is off, a revert of a changed disk or an ejected disk's discard asks first, as nothing keeps a history version then | The same, through `DeviceAction`, with the system's file pickers; the extension's save questions (Replace where the extension says Overwrite for an image changed after its disk was read), Save As... first for an image changed on disk; Save As titles say a file replaced is kept as a backup |
| The saved machine, restored when it starts again | Kept in its machine file's `state`, as the debug host keeps it, the app's own machines being recent quick starts ([phase 3](#phase-3-machine-files-and-media)); a recording is a changed tape, which switching and resetting the saved machine ask about as they do a changed disk; the Model 100's RAM image is written when it stops or the app closes, and at the journal's checkpoints once it has changed, as a debug session's is |
| The recovery journal: checkpoints, the stop notice, a crash offered as the app starts, and the off machine's kept disks | The same journal, named by the machine file's id: changed disks and tapes are kept as the machine runs, stops and the app closes, and are back in their drives, changed, the next time; Stop, Restart and closing ask only about a disk the journal cannot keep; a run that did not end cleanly is offered as the app starts, the machine waiting off, with **Recover**, **Review** and **Discard**; a drive's row says `kept from the last run` and how its disk is kept, and is marked `⚠ recovery behind` when its journal cannot keep up; showing another machine sets the one kept aside with its journal (local data's `desktop.json`), offered as the app starts with **Show It** and **Discard** until the person decides ([the media plan](MediaPersistence.md#phases)) |
| The panel's keys: Ctrl (latched), Ctrl-C, Ctrl-Reset, Esc, Open and Closed (or Solid) Apple, the II's game-port buttons, Break, Clear, Hold, F1, F2, Reset, Clear Screen | The person's own keys, by machine, listed in the panel the status bar's keyboard icon opens; those a PC's keyboard lacks, and reset, are buttons there. Ctrl and the Apple keys are held rather than latched |
| Ctrl+F12 or Ctrl+Break to reset, the Alt keys for the Apple keys, Shift+Insert and right-click to paste (at the machine's typing pace) | The same on the screen, but the right button over a running Alto's or Atari ST's picture, or an IBM PC's, a Tandy 1000's, a 64's or a 128's with a mouse, is its mouse's |
| The mouse card: a click captures the pointer, Esc lets it go | The pointer over the picture is the mouse, mapped onto the bounds the program set: no capture, no Esc, and no platform calls |
| A session that ended: its last picture dimmed, with Restart and Start Machine | An off machine's last picture dimmed over black, with Start This Machine and Machine Library |

`--tour folder` walks the window through these (running, a row selected, off, New Machine with a search, a setting, a card
added, a dialog, a notification, the light theme, the settings, a TRS-80 and a crashed 64) and saves a picture of the window at
each, so the look can be checked without a person at the keyboard; `--tour-disk image` adds a disk inserted, booted
from and stopped. A Color Computer prints on an FX-80, and the paper's window shows it as it prints. On the TRS-80 it
checks the printer's file lifecycle as Send to File... drives it: Level II's `LPRINT` reaches the open file as the
frames run, a file locked by another handle (on Windows) shows on the row as not written and the next file named gets
those bytes, eject closes the file with its bytes, and stopping the machine says the bytes held for no file in a
notification. It opens a `.d64` it makes as Open a Disk or Game does, and checks that a 64 loads and runs its program,
that the program's crash is explained, and that Restart as PAL loads it again. A failed check ends the tour with exit
code 1. `--media-tour folder` walks the [image explorer](../DiskImages.md#the-image-explorer) the same way, and `--library-tour
folder` the [libraries](../Devices.md#adding-a-library): a folder added as an archive, a disk inserted from it, saved as
the machine's own copy and put in again, then a title made of the images, found in All Titles and started on a machine
of its own, which Go To then finds. That tour keeps its data folder and settings in a new `places` folder in `folder`. The smoke run
also lists the rows of the Machine view's sections.

Not yet here, each needing more than these views:

- **The Memory row** and its banks, which open Retrocore Memory, an editor of its own.
- **Opening the BASIC program**, which edits it in an editor; the row shows its summary.
- **The beam overlay**, which marks the beam while a debugger has the machine stopped, and so has nothing to show
  here.

What the views turned up:

- VS Code has no `eject` Codicon, so the desktop app draws one in the Codicons' style, and the extension's Eject
  action has the same picture as an SVG (`eject-light.svg` and `eject-dark.svg`).
- Avalonia reads a colour with alpha as `#AARRGGBB` where VS Code's themes write `#RRGGBBAA`; the palette converts
  them.

### Phase 3: machine files and media

The app opens and writes `.machine.retrocore` files and shares settings, the recovery journal and the history, as those
plans' phases land. This is where the two hosts are tested against each other. Its machine and those it sets aside are
recent quick starts, any of which **Save as Machine...** moves into a data folder ([decided 2026-12-11](#decided-2026-12-11)); its old
settings' machines are not carried over ([decided 2026-12-14](MachineFiles.md#decided-2026-12-14)). Machine files'
[sixth phase](MachineFiles.md#phases) says when that is done.

**Machine files, built 2026-12-15.** The app opens and writes machine files as machine files'
[sixth phase](MachineFiles.md#phases) describes it: the file it is given (the file association's open command), else
the one it showed last, set up through `MachineFileStart` with its recovery journal; Start Machine, New Machine and
`--machine` make recent quick starts; machines left with kept media are set aside (local data's `desktop.json`); the
pane's **Machines** section, with stars, **Show This
Machine**, **Open Machine File...** and **Save as Machine...**, the star also on the machine's row; the media history's
settings in the Settings view; Save As and Record starting in the machine's `Disks\` and `Tapes\`; and, on Windows,
the published app's association of `.retrocore` for the user. Not here yet: the
association on Linux and macOS, which comes with their packages ([phase 4](#phase-4-linux-and-macos)); and the data folders' locations, which only
`locations.json` sets.

**Machine Library, 2026-12-16.** The pane's Machines section became a view of its own, the **Machine Library**, which
the app opens with: New Machine and Open Machine File at its top, then Recent, Starred and Saved, with unsaved machines
marked by a dot. Machines no longer start by themselves; `--start` starts one ([the window](#the-window)).

**Opening a disk or game, built 2026-12-22.** **Open a Disk or Game**, first in the library, starts a disk, tape,
cartridge or program without asking for a machine first; dropping the file on the window, or naming it on the command
line, does the same, and a machine file dropped is shown. `StartFile` picks the machine: by a disk's file system, by where
a Commodore disk's first program loads, and by the extension; it asks when several makers' machines take the extension
and the contents do not say, as for a `.rom`. The notification says which machine it chose, with **Use Another
Machine...**. On a machine that waits at its prompt it types what loads and starts the program, and stops when the person
types or the program starts itself (**Load commands**, below). On the 64, Atari and TI the arrow keys and
Ctrl become the joystick, as the status bar's **Joystick** makes them. An Atari's disk or program starts without BASIC.
While a machine runs, and for a file dropped on one that is off with the library not showing, it asks first: **Insert
in** each drive of that machine that takes the file, or start a machine with it in that one's place. A disk or tape
inserted starts and resets nothing. What the person chose, a drive or a machine, from any of these lists, is not said
again: a drive's insert shows no notification, and a machine's start only the joystick's keys, where it has one.

**A machine whose processor stopped** says so over its picture: what happened, that the real machine would stop too, and
**Reset**; one with a video standard also offers to restart as PAL or NTSC, and loads what Open a Disk or Game opened
again.

**A saved machine's disks, 2026-12-22.** Save as Machine... offers to copy the images the machine uses from elsewhere
into its folder (`Disks`, `Tapes` and `Cartridges`), leaving the originals as they are and saving unsaved changes to
the copies; the Machine section's **...** menu has **Check Out Disks...** for later. The file then names them
relative to its folder, in its drives, its `run` and its options, so the folder can be moved or copied whole. An image
that is not where the file says is named in a notification with **Locate...**, also on its drive's row; the others that
were beside it are found with it. A machine that is running is asked about first, with **Stop and Save**, as its folder
moves only while it is off.

**Load commands, 2026-12-23.** `LoadScript` has what to type for each machine, a prompt and an answer at a time, and
`StartupRun` types each when the screen's last line is its prompt: `LOAD` and `RUN` on the Commodores; `CLOAD` and
`RUN`, or `CLOADM` and `EXEC`, on the Color Computers and Dragons, by the type of the tape's first file; `RUN` or
`LOADM` with the name of the only program on an RS-DOS disk; the TRS-80s' `Cass?` and `Memory Size?`, then `CLOAD` or
`SYSTEM`; BASIC from the Model 100's menu, then `CLOAD`; `CHAIN""` on a BBC Micro, which starts a tape without the
disk interface; and `CLOAD` on an Atari. An Atari's boot tape starts with the launch's `boot`, which holds START and
presses RETURN. Nothing is typed for a tape whose contents don't tell what it needs, a disk with several programs, a
Model 100 `.co` or `.do` file, a DragonDOS disk, a TI-99/4A or Apple-1 tape, or an Atari `.wav`.

**Choosing a machine for a file, 2026-12-23.** The list starts with the machines used lately, and has the others in a group
for each family when there are many. Starting another machine while one runs asks first, once,
unless the choice was to start the file in another machine.
A `.zip` file opens as the image in it, asking which when it has several; the copy is kept in local data's `Unzipped`,
with what is saved to it.

**Drives, 2026-12-23.** Disk drives are an expansion on the Atari 8-bits and the Model III, a 1571 or 1541 is on the C128, and
the Model 4 and 4P come with theirs; a Model 4 started with a tape has none, as its ROM would wait for a disk.

**Pause, full screen and copy, 2026-12-23.** The status bar pauses the machine, which stays paused until the person resumes
it, and gives the picture the whole screen, as Alt+Enter does. The screen's menu has **Copy Screen Text**, **Copy
Picture** and **Full Screen** beside Paste.

**Joysticks, 2026-12-23.** The arrow keys and numeric keypad, and game controllers, are also the joysticks of the VIC-20,
C128, Color Computers, Dragons and BBC Micro B (`JoystickPorts`). A file opened turns the keys on where most games read
switches, and leaves them the arrows on a Color Computer, a Dragon and a BBC Micro, and since then on the IBM PCs, the PCjr and the
Tandy 1000s, as most programs for DOS read the arrows as keys. Only the Desktop reads game controllers on these five; a debug
session's `controllers` doesn't.

**Hard disks and GS/OS, 2026-12-23.** An `.hda` opens on the hard disk port of a Macintosh Plus, or of the machine picked
when it isn't a Macintosh's. A ProDOS disk with `SYSTEM/START.GS.OS` opens in an Apple IIgs, any other in a IIe. The Insert
dialogs can show every file. An Apple II without a drive offers **Add Disk Drives**, a Disk II in slot 6, rather than
starting with one, whose ROM would wait for a disk.

**Notices, names and settings, 2026-12-23.** The title, the status bar and the screen of a machine that is off have the
saved machine's name, and that screen no longer keeps another machine's picture. The same notice said again takes the
last one's place, and one that says what went wrong closes after 30 seconds with the window in front, unless it asks
something or the pointer is over it. **Settings** has the volume, which is kept between runs, whether controllers are
read, the folders of saved machines, with the one new machines go in, and the folders of original
ROM files, in the order they are looked in. A machine uses the first folder that has its own ROMs in place of the
SDK's build, unless its configuration asks for that build (`roms: sdk`) or names a folder (`romDirectory`). Its drives and
cards look in the folder it uses, then in the others in order, unless it names one. Chips in these folders that can't be
read are passed over, unless the machine's variable names the folder too.

**Switching machines, 2026-12-23.** Another machine starts on its own monitor and display, not the last one's, and the
notifications about the last one go as it takes its place; those about disks other machines still keep stay.

**The image explorer and the drives, 2026-12-22.** Putting an image with unsaved changes in the image explorer into a
machine asks to save it first, and saving one there that a drive holds says that the drive still has it as it was, with **Read
It Again**.

**Sound, 2026-12-22.** Display and Sound's **Sound** and the machine's Sound setting are one, kept in the machine's file;
a machine without that setting, such as the Altair, keeps its sound while the app is open.
A Mockingboard added while the sound is on is heard at once.

**The machine tab by use, 2026-12-23.** The Machine, Drives and Display and Sound sections became the machine's header
and **Disks, Tapes and Cartridges**, **Expansions** and **Built In**, and what Display and Sound held went to the status
bar, with buttons to start, stop and restart the machine and to mute it. Switch Machine is gone, as the Machine Library
picks another machine.

**Starting a machine with media, built 2026-12-05.** Start Machine asks, after the machine, what to start it with, as
the extension's second quick pick does: **Just the machine**, then **An executable**, **A cartridge**, **A disk image**
and **A tape**, each only where the machine takes one, with the extension's details (an Atari's cartridge takes BASIC's
slot, the 64's goes in the expansion port, a BBC Micro boots its disk as SHIFT-BREAK does). The file chooser offers the
machine's formats for it, and a file of any other extension is refused with the ones it takes, as some systems' choosers
let any file through. `MachineCatalog.Configuration(machine, kind, path)` makes the launch options
`startFlow.ts`'s `setupConfiguration` does: an Apple II's disk is its `diskImage` (a `.d13` installing the 13-sector
Disk II), any other's the first of its `disks`, which a BBC Micro `boot`s; a tape goes in `cassette`, or the PETs'
`cassette1`; a cartridge in `cartridge`, with `basicCartridge: "none"` on the Atari; an executable in `executable`. The
configuration is named for the machine and the file, such as `Commodore 64: game.crt`, and its settings refuse what the
file needs gone, as the extension's do: a machine started with disks keeps its drives, and an Atari started with a
cartridge keeps BASIC out of its slot.

The formats are a second copy of `machines.ts`'s (`diskFormats`, `tapeFormats`, `tapeOption`, `cartridgeFormats` and
`executableFormats`), as the Desktop's catalog already is of its choices: `DesktopStartMediaTests` reads that file and
fails when the two differ, and checks `startFlow.ts` still maps them as the Desktop does. A single source both hosts
read, a JSON file `machines.ts` imports, waits on the extension's build taking files from outside `src`.

Not offered, as the Desktop's host builds machines through `OffMachine.Build`, which does not run them: a **program**
(`program`, which the debug session loads and starts), a **source** file, a source on a fresh **DOS 3.3 disk** or a
**BASIC** file, which need the debugger's assembly and loading. A Commodore `.prg` starts as a tape, which `LOAD` reads.
Not checked here: the GUI itself, which the tests cannot drive (the picks and the file chooser were not opened; the
configurations they make were built into machines); the Model 100's and the Tandy 102's tapes, as those machines are
built only from the user's ROM. A machine kept with a start file that has since gone is still built as the app starts,
without it, and its Machine section says which file is gone (`MachineCatalog.WithoutGoneMedia`); the kept configuration
still names it, so it is back once the file is.

### Phase 4: Linux and macOS

Publishing and testing on linux-x64 and osx-arm64, with Wayland and the macOS menu bar.

## Decisions (agreed 2026-11-14)

- **Avalonia 12 with SDL3** for audio and controllers, and Avalonia's GPU-backed Skia for the screen, proven by a spike.
- **Windows, macOS and Linux**, with Windows tested first.
- **AppleSharp stays** as the minimal SDL emulator; changed on 2026-12-11, [below](#decided-2026-12-11).
- **Retrocore Desktop** is the working name, for the window title, `src/Retrocore.Desktop` and `retrocore-desktop`.

### Decided 2026-12-11

Decided by the user with [machine files](MachineFiles.md#decided-2026-12-11)' open questions:
- **AppleSharp is to be retired**, as Retrocore Desktop runs the Apple IIe and every other machine and is the
  standalone host machine files are for. (Done 2026-12-13: AppleSharp was removed.)
- **`Retrocore.Hosting` comes next**, before machine files' first phase, which builds on it.
- **Its machines become recent quick starts** when it moves onto machine files, with **Save as Machine...** offered for
  the one it was showing. (Since [2026-12-14](MachineFiles.md#decided-2026-12-14) nothing is carried over from its old
  settings; Save as Machine... is there for any recent quick start.)
