# Backlog: Retrocore Desktop

What is left of the plan for the standalone app. [Desktop.md](../Desktop.md) describes the app as it is.

- **Linux and macOS.** Publishing and testing on linux-x64 and osx-arm64, with Wayland and the macOS menu bar, packages
  for each, and in them the association of `.retrocore` files, which only Windows has now.
- **60 Hz on a local display.** The pacing was measured on a PC that drives a 32 Hz remote display: frames kept to its
  rate, with a 99th percentile within 0.7 ms of the median. At 60 Hz the goal is 60 frames a second with a 99th
  percentile under 20 ms, and the machine keeping its clock (`--smoke-seconds`).
- **The Memory row** and its banks, which open Retrocore Memory in VS Code, an editor of its own.
- **Completion in the BASIC program's window**, as the extension's editor has, and **opening it from the Machine view's
  BASIC row**, which shows only its summary. **Open** there doesn't read a program from a disk image.
- **The beam overlay**, which marks the beam while a debugger has the machine stopped, and so has nothing to show here.
- **A program, source or BASIC file to start with**, or a source on a fresh DOS 3.3 disk, which need the debugger's
  assembly and loading. The app builds machines through `OffMachine.Build`, which does not run them.
- **One source for the catalog.** `MachineCatalog` repeats `machines.ts`, and tests compare them. A JSON file that both
  read waits on the extension's build taking files from outside `src`.
- **The history from a drive's menu.** **Show History...** restores, pins and deletes a version. VS Code also compares
  versions, labels them, saves one as a file or over the image, and turns one disk's history off.
- **A crash test that ends the app's process.** `DesktopRecoveryTests` lets go of the journal in process. Ending the
  process needs a display to run the app on, or a virtual one.
- **Not yet tried:** the system's theme changing while the app is open; the Replace question when recording to a tape
  file that is there; starting a Model 100 or Tandy 102 with a tape from the file chooser, and the dialogs of **Save as
  Machine...** and **Open Machine File...**, none of which the tests can open; changing the history's settings in the
  window; and the published app's `.retrocore` file association.
- **A tube's curve** as another effect on the [picture](../Desktop.md#the-picture).
