# Retrocore Desktop

Retrocore Desktop is the standalone app that runs Retrocore's machines, with the machine views, drives and display
options that the VS Code extension has. New to it? [Get started](https://jeremykuhne.github.io/Retrocore/get-started.html)
goes from the download to a first program. [Development.md](Development.md#frameworks-native-aot-and-pgo) says how to run
it from this repository and publish it. The machines, their media and the recovery journal are the same in both, from the `Retrocore.Hosting` library,
and both open the same [machine files](MachineFiles.md). Its media library is in
[Libraries.md](Libraries.md#in-the-media-library) and its image explorer in [DiskImages.md](DiskImages.md#the-image-explorer).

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

- **The activity bar** has, from the top, the machine icon (the same small computer as the extension's) for the shown
  machine and the library icon for the **Machine Library**, whose title row has a magnifying glass for [Go
  To](Libraries.md#go-to). Those two open their views in the side pane, as VS Code's activity bar does; clicking the
  open view's icon collapses the pane. The same library with a floppy disk opens the [media
  library](Libraries.md#in-the-media-library), a window of its own, and a gear at the bottom opens the settings.
- **The machine's drives** are in the activity bar too, under the media library's icon and a thin divider: a 5¼-inch,
  3½-inch or 8-inch floppy or a cassette, each over the few characters the machine's commands name the drive by, such as
  `S6,D1`, or its number, unless it is the only one and has none. A click opens the drive in the side pane, and a second
  closes it; an image dropped on one goes in that drive, without the question a drop elsewhere on the window asks, and
  one the drive doesn't take can't be dropped there; a right-click has everything the drive's row in the pane has. An
  empty drive is fainter than the other icons, and one that reads, writes or seeks has its row's colour. Four show at
  most, and the rest are in the pane, as hard disks are. A tape drive shows when the machine has no floppy drive, or
  while a tape is in it.
- **A drive's pane** has the title or file name of what is in it, its library, file and whether it changed, and one row
  of buttons: New disk, Open file, Open from media library, Eject, Save image, Write protect, Explore files, Show
  history and, when the drive's menu has anything else, More; a tape drive has its keys under them. They keep their
  places, and one with nothing to do is dim and says why. A dot by the name marks a changed disk. Below are **Info**,
  what the library says of the disk and what it holds; **Same Title**, the title's other disks; and **Suggested**: what
  the machine's drives held lately, then the libraries' disks for the machine, with a search of all of them. A click on
  a row inserts it. Open from media library lists the titles that the drive takes, to insert one. A drive's row in the
  Machine view opens to the same.
- **The machine's printers** are below its drives, when one with paper is connected: a click opens the window with its
  paper, and a right-click has what the printer's row in the pane has for its paper and its file, with **Printer
  Fonts**, which opens a page of every printer's characters in the browser, from TrueType fonts that it writes to local
  data's `Printer Fonts` folder. The icon is faint while the machine is off. Two show at most.
- **The Machine Library** has **New Machine** (the machine picker, for a new quick start) and **Open Machine File** as
  icons in its header, above these sections:
  - **Recent**: the machines opened last, the last first: the quick starts, which are not saved yet, and ten others;
  - **Starred**: the starred machines from the other sections;
  - **Saved**: the locations that machines are saved in, Retrocore's data folders, each a box with its machines.
    **Add Location…** in the section's header lists another folder. A location's **...** menu opens it, makes it the
    one that new machines go in, or takes it off the list, which leaves its files. A machine's menu renames it, moves it
    with its folder to another location, shows it in its folder, or deletes it to the Recycle Bin or Trash, where the
    system has one;
  - **Started from a Launcher**: the [games' machines](#games-started-from-a-launcher), closed until it is opened, and
    there only when a launcher has started one.

  A machine that isn't saved (a quick start) has a dot after its name, as an unsaved editor tab does, and a save
  action for **Save as Machine...**, which asks for its name and location; the Machine view has the
  dot beside the name, and the action in the **...** menu. Choosing a machine in the library shows it, off, and switches
  the pane to the Machine view.
- **Starting.** Nothing starts by itself. A plain launch opens the Machine view with the machine shown last, off, or
  the library when there is none; a machine file or `--machine` opens the Machine view with that machine off.
  `--start` starts it as well. A smoke run or tour starts its machine.
- **The side pane**'s Machine view starts with the machine: its icon, name and state, Start or Stop, Restart, the star,
  and a **...** menu. Below are sections by what they are for, each of which collapses, as VS Code's views do:
  - **Disks, Tapes and Cartridges**: the drives, recorders and cartridge ports with what is in them, each opening to the
    buttons and lists of a drive's pane, with the same insert, eject, lock and save actions as the extension's Drives
    view. An empty drive's menu has the ways to fill it: **Insert a Disk...**, what it held last (**Insert game.dsk
    Again**), remembered by machine and drive in local data's `desktop.json`, and **New Blank Disk...**, which makes a
    formatted disk of a system the machine runs, as the image explorer's New Image does, or one of the drive's own
    blanks. None is offered where no disk made would do, such as on a Model I without a doubler;
  - **Expansions**: what was added to the machine: cards, cartridges that add hardware, and devices on its ports. Its
    **+** asks which device, then where it goes when there is more than one place. An Apple II's printers are one entry,
    **Printer**: each goes on a card of its kind that has none (and isn't set for a modem), or comes with the card in the
    slot that the list names, and on a IIgs the list asks whether it goes on the printer port or a card, unless
    no slot is free and the port is all there is. The printer is under its card, and can be taken off it alone;
  - **Built In**: what the machine came with, its settings and its ROMs, closed until it is opened.

  What can change only while the machine is off, such as a cartridge, has the same buttons dimmed while it runs, with a
  tooltip that says to stop it.

  The pane opens over the screen, partly transparent (95% opaque unless changed, so the machine shows faintly through
  it), with a shadow along its edge. It is as wide as its contents need, within the window, so nothing is cut off;
  dragging its edge sets a width of the user's own, and double-clicking the edge fits it to its contents again.
- **The status bar** runs the whole width: the machine and its state, its speed and frame rate, the busy drive, and on
  the right buttons to start, stop and restart it, its speed, sound (with mute) and display, each opening a small panel,
  and full screen, and what shows a setting or opens a window: the keyboard joystick, the 128's display and locking
  keys, an Altair's or IMSAI's front panel, and [the BASIC program](#the-basic-program). The keyboard icon opens the machine's keys over the bar: what the
  person's keyboard does in it, a key to a line, and buttons for the keys a PC's keyboard lacks, such as the 64's
  Restore, and for reset. A click elsewhere or Esc closes it.
- **The screen** takes the keyboard when clicked or when the pane is closed, and gives it back with Ctrl+Shift+E (to
  the pane, as in VS Code) or a click in the pane. Paste types text into the machine, as the panel's Paste does.
- **Go To** (Ctrl+Shift+P, also while the screen has the keyboard) finds [machines, titles and
  images](Libraries.md#go-to).
- **Light and dark.** The window follows the system's light or dark mode by default, and changes with it while open.
  **Settings → Appearance → Theme** picks Follow System, Light or Dark. The colours are VS Code's Light Modern and
  Dark Modern, so the window reads as the editor beside it does; Avalonia's own controls follow the same variant.
- **Zoom.** The window's controls, including the message and buttons shown when the machine is off, zoom to
  50, 75, 100, 125, 150, 175, 200, 250 or 300%:
  - Ctrl+= (or Ctrl++) zooms in, Ctrl+- zooms out and Ctrl+0 goes back to 100%, whenever the screen does not have the
    keyboard: while it does, those keys go to the machine;
  - Ctrl with the mouse wheel always zooms, anywhere in the window and even while the screen has the keyboard. The
    wheel alone looks back along a Teletype's paper;
  - **Settings → Appearance → Zoom** is a drop-down of those sizes, which also takes any other from 50 to 300%
    typed in it. The keys and the wheel go from a typed one to the next of the list.
  - Menus, tooltips and drop-down lists are as large as what they open from. On Windows 11 the system rounds
    their corners, as with low-latency drawing on they have no transparency to draw their own.
  - The media library and the image explorer have the same zoom, with their dialogs and notifications; the keys and the
    wheel in any of the windows change all.
- **Settings** are a view of their own: the gear at the bottom of the activity bar switches the side pane to them, as VS
  Code's activity bar switches views. Appearance has the theme, the zoom, a **Pane opacity** slider (50% to 100%) for
  how much of the machine shows through the pane and, on Windows, **Low-latency drawing**, off by default, which sends
  pictures to the display more directly but can make a variable refresh display, such as a G-Sync one, flicker. Others have the volume, whether game controllers are read, the media
  speeds, whether to keep a history and its size, the libraries, and the ROM library. They are kept in
  Retrocore's roaming `settings.json` ([machine files](MachineFiles.md#settings-and-locations)) under `desktop`, apart from
  VS Code's own theme and zoom, but for the history, which the hosts share under `media`, and the folders, which are local
  data's: the libraries and the places ROMs come from in `locations.json`, and ES-DE's folder in `desktop.json`.
  **Launchers** adds Retrocore to ES-DE ([below](#es-de)). **About Retrocore** has the app's version, and
  [newer ones](#updates).

## The picture

**Sharp keeps the picture's whole-pixel size independent of UI zoom. Fit always shows the complete picture**
inside the actual space left by the activity bar and status bar, preserving its aspect ratio as the window or
UI zoom changes. Sharp enforces a minimum window size for its first whole-pixel step; if the desktop cannot
accommodate that size, Sharp clips rather than using fractional scaling.

**Authentic** is the shape a monitor of the machine's time gave the picture, as large as fits with each scan line a
whole number of screen pixels tall, once there is room for two, and dots even to within half a pixel. With room for one
but not two, where lines would blend, it is Sharp's size if that fits. The shape comes (`PictureShape`) from the dot
clock of a machine that keeps a television's time: a dot is 0.75 as wide as tall on an NTSC 64, 0.94 on a PAL one, and
0.86 for each of an Apple's 280. That of one with a monitor of its own comes from what the monitor's documents give or
have it adjusted to, or, for the PET, the TRS-80 Model I and IBM's 5151, whose manuals don't say, from photographs and
films of them; IBM's 5154 is taken as 4:3. It is the default. A shader draws it (`PictureDrawing`), or the CPU where Skia
does not take the shader (`PictureScaler`). The choice is kept in the settings, and `--scale` sets it.

**Picture width**, below it for the machines whose picture a beam draws, makes Authentic's 80% to 120% as wide, in steps
of 5%, as a monitor's own width control does: monitors were each adjusted by hand, and four PETs' pictures measured from
1.34 to 1.67 times as wide as tall. 100% is the machine's shape above, and a click on the number goes back to it. The
picture stays as tall as at 100%, and gets no wider than the window. The width is kept for each kind of machine.

**Effect** in the same panel draws the picture's scan lines, with any of the three (`PictureShaders`): the scale's own
picture darkened between lines, less so where it is bright, and nowhere spread, so text stays as crisp. Lines are
brightened by what the dark takes, as far as their color has room, so only bright colors look dimmer: white keeps about
89% of its light. Two bright colors within about 12% of each other's light can so change places. It is off unless
chosen, for each kind of machine, needs two pixels to a line, and is left out where Skia does not take the shader;
`--scanlines` chooses it. How dark it gets is by eye, as no document gives it.

**Mask**, below it for the machines with color screens, draws a color tube's phosphors, with or without scan lines:
**Aperture grille**'s stripes or **Shadow mask**'s dots. Each pixel shows more of one or two of red, green and blue and
less of the rest, so that a triad has the picture's color and light; bright colors have less room, so the mask is
fainter there and white keeps about 87% of its light, and two bright colors of different hues within about 13% of each
other's light can change places. As on a tube, the mask belongs to the glass, the largest 4:3 picture the space has room
for, and stays where it is whatever the machine shows (`PictureMaskShape`): modes with other dots, lines or picture
sizes don't change it. A triad is a whole number of pixels, two or more, so the mask makes no moiré with the display's
pixels: the number nearest to what puts 757 across the glass for a VGA, as on IBM's 8513, and 600 for the other
machines. In a small window both round to the same number. The picture's dots don't line up with it, so narrow ones
differ a little in tint. It is left out where a triad would be under a pixel and a half wide and on a monochrome screen,
is off unless chosen, and is kept for each kind of machine; `--mask grille` or `--mask shadow` chooses it.

**Persistence** there is made on the CPU, in the machine's own frame before it is scaled (`PictureAfterglow`), so it
works with every scale and with the scan lines, and Copy Picture has it. **Steady** shows a dot that has gone back and
forth between two colors for six frames as the mix of their light, as the eye sees sprites that take turns; one that
flickers every third frame, or moves as it flickers, stays as it is. **Short** and **Long** do the same, and let what
goes dark fade: a P1 phosphor's 24 ms to a tenth of its light, or a P39's 150 ms, by the decay table and curve in
Hewlett-Packard's Application Note 115. Only a dot that flickers is ever dimmer than without it, and a brighter color
fades over a dimmer one as over black, so still text is as it was. No document found says which phosphor each machine's
monitor had, or gives an amber's, so the choice is the user's, for each kind of machine, and off at first;
`--persistence none|steady|short|long` sets it. An interlaced picture has both its fields in every frame, so its rows
don't fade between them. While it is on, the picture is taken once in each of the machine's frames
(`IDisplay.FramesPerSecond`), up to normal speed; sped up, only those shown are, and nothing is mixed. The 128's 80
columns don't say their rate, and are taken 60 times a second.

For the Model 100, the Tandy 102 and the STacy on its own panel, whose pictures have no scan lines, **Effect** has
**LCD** instead (`LiquidCrystal`): the gaps between the panel's dots, each kept to its dot's last pixel or two so the
dots stay sharp, a **Contrast** slider in place of the machine's dial, and dots that take 150 ms to darken or clear, or
on the STacy, whose dots are blue on white, 80, so a moving cursor or scrolling text trails. The gaps need two pixels to
a dot and the shader; the rest shows without them. It is off unless chosen, and `--lcd` chooses it. The STacy's own
panel has no **Screen** choice. The side pane overlays the picture, so opening or resizing it does not change any mode's
sizing. The pane keeps its width, scrolling when its zoomed contents need more.

## Starting machines

**New Machine**'s picker (`MachinePicker`) has the groups on the left, by maker or family (Apple, IBM PC, Color
Computer), with **Recent** (the machine shown and those opened last) first, and the chosen group's machines on the
right, each with its processor and memory. It opens on Recent once that has two machines, and until then on the shown
machine's group. The versions of a machine, such as the enhanced and original IIe, are buttons on one row (under it in a
narrow or zoomed window), and the selected one's full description is at the bottom. The search takes nicknames and words
in any order, whatever their punctuation (`c64`, `mac plus`, `trs80 level 1`). Among the groups' machines Up and Down go
on from one group to the next, and Tab and Page Up and Page Down go by group; in what a search found, the arrows and
page keys go by rows. Left and Right choose a version. `MachineDirectory` has the groups, summaries and nicknames, and
tests check that it has every machine of the catalog and the groups of the extension's quick picks (`machineGroups`).

A disk, tape, cartridge or program dropped on the window, or named on the command line, starts without asking for a
machine first. A machine file dropped is shown.

- **Which machine.** `StartFile` picks it by a disk's file system, by where a Commodore disk's first program loads, and
  by the extension. A ProDOS disk with `SYSTEM/START.GS.OS` opens in an Apple IIgs, as a 3.5-inch WOZ and a capture of a
  3.5-inch ProDOS disk do, and any other ProDOS disk in a IIe. It asks when several makers' machines take the extension
  and the contents do not say, as for a `.rom`. The list then starts with the machines used lately, and has the others
  in a group for each family when there are many. The notification says which machine it chose, with **Use Another
  Machine...**. `--model` on the command line names the machine instead.
- **With a machine running**, and for a file dropped on one that is off while the library isn't showing, it asks first:
  **Insert in** each drive of that machine that takes the file, or start a machine with it in that one's place. A disk
  or tape inserted starts and resets nothing.
- **A `.zip` file, a [compressed image](DiskImages.md#compressed-images)** such as `.dsk.gz`, or a **[ShrinkIt
  archive](DiskImages.md#shrinkit-archives)** (`.shk`, `.sdk`, `.bxy`) opens as the image in it, asking which when it has
  several, and so does one that is inserted in a drive. The copy is kept in local data's
  `Unzipped`, with what is saved to it.
- **An Atari's** disk or program starts without BASIC.

**Load commands.** On a machine that waits at its prompt, Desktop types what loads and starts the program, and stops
when the person types or the program starts itself. `LoadScript` has what to type for each machine, a prompt and an
answer at a time, and `StartupRun` types each when the screen's last line is its prompt: `LOAD` and `RUN` on the
Commodores; `CLOAD` and `RUN`, or `CLOADM` and `EXEC`, on the Color Computers and Dragons, by the type of the tape's
first file; `RUN` or `LOADM` with the name of the only program on an RS-DOS disk; the TRS-80s' `Cass?` and `Memory
Size?`, then `CLOAD` or `SYSTEM`; BASIC from the Model 100's menu, then `CLOAD`; `CHAIN""` on a BBC Micro, which starts
a tape without the disk interface; and `CLOAD` on an Atari. The MSXes, the ZX Spectrums, the ZX81s, the Amstrad CPCs and the IBM
PCs' cassettes have theirs too, the Jupiter Ace gets `LOAD` or `BLOAD` with the name of the tape's first file, and an OS-9 disk on a Color Computer gets `DOS`. An Atari's boot tape starts with the
launch's `boot`, which holds START and presses RETURN. Nothing is typed for a tape whose contents don't tell what it
needs, a disk with several programs, a Model 100 `.co` or `.do` file, a DragonDOS disk, a TI-99/4A or Apple-1 tape, or
an Atari or Jupiter Ace `.wav`. A machine file or a library's title can have a [startup script](Devices.md#startup-scripts) of its own.

**Drives.** A Model 4 started with a tape has no disk drives, as its ROM would wait for a disk. An Apple II without a
drive offers **Add Disk Drives**, a Disk II in slot 6, rather than starting with one, whose ROM would wait for a disk
too.

**A machine whose processor stopped** says so over its picture: what happened, that the real machine would stop too, and
**Reset**. One with a video standard also offers to restart as PAL or NTSC, and loads the opened file
again.

**Switching machines.** Another machine starts on its own monitor and display, not the last one's. A machine left while
its recovery journal keeps anything is set aside, and offered as the app starts with **Show It** and **Discard** until
the person decides. Stop, Restart and closing the app keep the changed disks and tapes in the journal, and ask only
about what it cannot keep. Stop then says what it kept, with **Save All**, **Review** and **Discard**. After a run that
did not end cleanly, the machine waits, off, with **Recover**, **Review** and **Discard**.

**Several windows.** Each copy of the app that is open has a machine of its own. When the machine shown last is open in
another window or in VS Code, a new window opens in the Machine Library instead, with the most recent quick start that
is free, or a new one, behind it. The library marks a machine that another has as **open in another window**, and
choosing it, or opening its file, brings that window forward (`WindowCaller`). One that VS Code has is marked the same
way and does not open from the library, nor from the Finder on macOS. Its file, opened from Windows' file explorer or
named on the command line, does, with a notice that its changed disks and tapes are lost unless they are saved before it
stops. The recent images and what each drive held last are shared: each window adds its own changes to what the others
saved. The places ROMs come from are shared too, and read again before each change.

**Saved states.** Any Apple II but the IIgs can save where it is and go back there. **Save State** (Ctrl+Shift+S) and
**Load State...** (Ctrl+Shift+L) are in the screen's menu and the machine's **...** menu. A state has the machine's
memory and cards, its picture, its disks as they were and the paper in its printer. A load puts those disks back in the
drives as unsaved changes, never touching an image file, and **Undo** returns to the machine as it was before. The
states are in the `States` folder beside the machine file.

**Name...** on the notice that a state was saved gives it a name, which **Load State...** shows in place of its time.
Each saved state there has **Rename...**, **Export...** and **Delete** at its right end, and **Undo** on the notice of a
deleted one brings it back.

A hard disk, any image over 4 MB, is kept in this PC's [media history](Devices.md#the-media-history) instead of being in
the state's file, and saving such a state says so. It is kept there for as long as a state needs it, unless you delete it
or clear the history. An exported state has its hard disks in its file too, so **Load State from File...**, at the end of
the list, loads it on another PC.

A state needs the same system ROM, and a Retrocore whose parts hold the same values: another version can refuse it. A
machine started with a hard disk image loads only states with the hard disk's card, and one with Disk II ROMs of its own
only states with that Disk II. The other machines can't save their state yet ([what is left](backlog/SaveStates.md)).

A printer goes on in the middle of its page, with the pages before it. A file that it printed to isn't attached again:
what it prints is held until a file is named, and that file gets the whole job.

**Carrying on.** One of those machines that is running when it is closed, or when another is shown in its place, carries
on from there when it is opened again, with **Start Fresh** beside the notice that says so. Its place is used once. It
starts afresh instead, and says why, when a disk was changed or taken out since. **Settings → Sound and Controllers → Carry on**
turns this off. A launcher's games always start afresh.

**Saving a machine.** **Save as Machine...** offers to copy the images that the machine uses from elsewhere into its
folder (`Disks`, `Tapes` and `Cartridges`), leaving the originals as they are and saving unsaved changes to the copies.
The machine's **...** menu has **Check Out Disks...** for later. The file then names them relative to its folder, so the
folder can be moved or copied whole. A machine that is running is asked about first, with **Stop and Save**, as its
folder moves only while it is off. An image that is not where the file says is named in a notification with
**Locate...**, also on its drive's row; the others that were beside it are found with it.

**Disks open in the image explorer.** Putting an image with unsaved changes there into a machine asks to save it first.
Saving one there that a drive holds says that the drive still has it as it was, with **Read It Again**.

**ROM files.** The **ROM Library** window, which **Settings → ROMs** opens, lists the places ROMs come from, in the order
they are looked in. An Apple IIe, a VIC-20, a Commodore 64 or 128 and their disk drives, and an IBM PC, PC XT or PC AT get each ROM from [the library](Roms.md). Another machine uses the
first folder that has its own ROMs in place of the SDK's build, unless its configuration asks for that build (`roms:
sdk`) or names a folder (`romDirectory`). Its drives and cards look in the folder it uses, then in the others in order,
unless it names one. Chips in these folders that can't be read are passed over, unless the machine's variable names the
folder too.

### Games started from a launcher

A launcher, a program that lists games and starts each in its emulator, such as ES-DE, starts one here with:

```text
retrocore-desktop <image> --launcher --fullscreen [--model <id>[,<id>...]]
```

- **Each game has one machine**, made the first time and used again each time after, so what a game saves is there when
  it is next started. It is in local data's `Launched\Machines`, in a folder of its own with copies of the game's
  images. The game's own files are never changed.
- **Alt+F4 leaves the game**, on every machine, and so do **Back and Start held together for a
  second** on a controller. Escape is the machine's. The controller's buttons leave only while the window is the active
  one, and whether or not the machine reads controllers.
- **Closing the window saves** the changed disks and tapes to the machine's copies, without a question. What a copy
  cannot hold, or that cannot be written then, stays in the machine's recovery journal, as does what a crash or a power
  cut left, and is in the drive again the next time.
- **The first disk is back in its drive** each time, whichever was in it as the window closed. Only a disk with changes
  that are not saved stays, as a disk of the person's own can have: closing the window never saves to that.
- **A game on several disks starts from an `.m3u` file**, a text file with each disk's path on a line of its own, in order,
  from the file's own folder when it isn't a full one. A line that starts with `#` is a remark. The first disk goes in the
  drive, and **Ctrl+Shift+D puts in the next one**, after the last the first, saving the one before to the machine's
  copy. The machine has copies of them all. One in an archive must be the only image there. A game that uses two drives
  at once needs its second disk put in from the side pane.
- **A game is known by its file and the model it starts in**, or for a list, by its disks and that model. A file that was moved or renamed still leads to its
  machine, by its contents. When the file at the same place has other contents, the app asks whether to keep playing
  with the machine's own copies or to start fresh with the new file.
- **To start a game over**, choose **Start Fresh Next Time** in the menu of its machine, in the Machine Library under
  **Started from a Launcher**. The machine from before stays there, and **Use for This Game Again** goes back to it.
- **The app is otherwise left as it was**: the machine shown last and the recent machines and images do not change.
- The app exits with code 1 when the game did not start, after the window that says why is closed. A game that is open
  in another window does not start twice.

#### ES-DE

**Settings → Launchers** adds Retrocore to the emulators of [ES-DE](https://es-de.org), for the systems it has whose
games Retrocore starts:

1. Install ES-DE, and start it once so that it makes its folders.
2. In Retrocore Desktop, open **Settings → Launchers**. ES-DE is found where its installer puts it. For another
   copy, such as a portable one, select **Choose Folder...** and the folder with its program.
3. Check the systems whose games should start in Retrocore, if any, and select **Add to ES-DE**. The systems not checked
   have Retrocore as one more choice.
4. Start ES-DE again. To use Retrocore for a system that is not checked, pick it under ES-DE's **Other settings →
   Alternative emulators**, or for one game in the game's metadata. What is picked there wins over the checkmarks.

- Retrocore writes only `custom_systems/es_systems.xml` in ES-DE's data folder, where a person's own systems go. An entry
  there takes the place of ES-DE's own, so a copy of ES-DE's with all its emulators has Retrocore added, and the
  extensions of the images that Retrocore starts and of `.m3u` lists. A person's own entry only has Retrocore's command added, and one that has
  an emulator named Retrocore already is left as it is.
- **Update** shows when what Retrocore added is out of date: ES-DE's own emulators have changed since they were copied,
  or Retrocore is in another folder or starts other files.
- **Remove from ES-DE** takes the copies and commands out again. A copy that the person changed since stays, without
  Retrocore, and so do all of them when the person made the list the only one ES-DE reads (`loadExclusive`).
- The number beside a system is of the files in its folder that ES-DE shows, once Retrocore is added, and Retrocore can start.

#### LaunchBox

A plugin adds Retrocore to the emulators of [LaunchBox](https://www.launchbox-app.com) 14 or later. It has not been tried in
LaunchBox yet.

1. Build it with `dotnet build src/Retrocore.LaunchBox -c Release`. A zip of Retrocore Desktop has it built, in
   `LaunchBox\Retrocore`.
2. Close LaunchBox, make the folder `Plugins\Retrocore` in LaunchBox's folder, and copy `Retrocore.LaunchBox.dll` there from
   the zip, or from `artifacts\AnyCPU\Release\Retrocore.LaunchBox\net10.0-windows`.
3. Start LaunchBox, choose **Tools → Set Up Retrocore...**, and pick `retrocore-desktop.exe`.

- Retrocore is then one of LaunchBox's emulators, for the platforms whose games it starts, each with the machines to start
  them in on its command line. Another machine's name can be put there for a platform (`--model`).
- **A platform that had an emulator keeps it.** Under **Tools → Manage → Emulators**, **Default Emulator** beside the platform
  changes that, and a game's own menu can start it in Retrocore once.
- LaunchBox closes a game as the window's close button does, so the game's disks are saved, and its own command for the
  next disc is Ctrl+Shift+D. A game's discs reach Retrocore as an `.m3u` list.
- Choosing the menu item again asks for the program if it has moved, fills in what is empty, and adds the platforms that
  are not there, also any that were removed. What a person changed stays. To take Retrocore out, delete it from
  LaunchBox's emulators and delete the plugin's folder.
- Retrocore Desktop is started as a program, and the plugin has none of its code, so either can be replaced alone.

## The BASIC program

On a machine with a BASIC, the listing and pencil in the status bar opens the program in the machine's memory in a
window of its own, with the highlighting and the checks the extension's editor has.

- **Sync** (Ctrl+S) puts what is written there in the machine; until then it is only in the editor. A program that runs
  is stopped first, and BASIC goes back to its prompt. A paused machine has to be resumed first. A program with an error
  isn't put in the machine; the error is shown under the text, and a click goes to it.
- **Run** (F5) syncs and types `RUN`, or presses the ZX Spectrum's or ZX81's key for it. While a program runs, **Stop**
  (Shift+F5) is in its place, and presses the machine's own break key; F5 then does something only when there is a
  change to sync.
- **Open a Program File...** (Ctrl+O) reads a listing, a program stored as the machine's BASIC keeps it, or a TRS-80
  `.cas` tape into the editor. **Save to a File...** (Ctrl+Shift+S) writes the listing. **Find** is Ctrl+F.
- **Suggest Words as You Type**, the wand, is on at first. As a word is typed, the editor lists the BASIC's words that
  start with it, with their help, and the program's variables; after `GOTO` and the like it lists the program's lines.
  Tab takes the one chosen, and so does Enter once the arrow keys have chosen one; until then Enter starts a new line.
  Ctrl+Space lists them at any time, also with the wand off, and then finds what is typed inside words too.

The editor follows the machine: a line typed at BASIC's prompt, or a program loaded, shows there, and can be undone. The
dot at Sync says that the editor has changes the machine doesn't. When both changed, the window asks: **Compare** shows
them side by side, **Keep Mine** puts the editor's in the machine, and **Use the Machine's** shows the machine's. After
NEW, a reset or a restart, a program written in the editor stays there, to sync again. Closing the window or the app with
changes that aren't in the machine asks about them.

The machine waits for about half a second the first time the window looks at it, and after a restart, while the app
reads the source of its BASIC's ROM, for where BASIC waits for a command. A TI-99/4A has a program only once TI BASIC is
chosen from its menu, and a machine whose BASIC is a program, such as an Altair, once that is loaded.

## On a Mac

The app's own shortcuts take Command where this page says Ctrl, and menus and tooltips name them so: Command+Shift+P is
Go To, and Command+=, Command+- and Command+0 zoom, also while the screen has the keyboard. Ctrl still works for them
too. Command+V pastes in the machine, or in the box being typed in, Command+Shift+V pastes fast, and Command+C copies
the screen's text. Control+Command+F gives the picture the whole screen. Command+W closes a window; in the image
explorer and media library it closes the tab, and the window with the last one, but nothing while a file is being edited
there. A key pressed with Command never reaches the machine, whose control key is Control, so Control+F12 resets and the
Option keys are the Apple keys. The menu bar has what the window's buttons do, in **File**, **Edit**, **Machine**,
**View** and **Window**. `AppKeys` has the shortcuts, and `MacMenu` the menu bar.

Started while every display is asleep, the app opens once one wakes (`MacApp.WaitForDisplay`). A run that ends
by itself, such as a tour, says that none is awake and ends with exit code 1.

The first time that the app opens a file in Documents, on the Desktop, in Downloads or on a removable or network
drive, macOS asks whether it may. When the machine shown last is there, the window waits for the answer. After **Don't
Allow** the app opens on a new machine and says why; System Settings, Privacy & Security, **Files & Folders** changes
the answer. macOS keeps it for that build of the app, as it isn't signed by a developer Apple knows, so it can ask
again after an update.

## Keys, joysticks and the mouse

The person's own keys, by machine, are listed in the panel that the status bar's keyboard icon opens. The Alt keys are
the Apple keys, Ctrl+F12 or Ctrl+Break resets, and Shift+Insert or a right click pastes, but over the picture of a
running machine that has a mouse with a right button (an Alto, an Atari ST, an IBM PC, a Tandy 1000, or a 64 or 128 with
a mouse) the right button is its mouse's. Nothing captures the pointer: an Apple's mouse card gets the pointer's place
in the picture, mapped onto the bounds that the program set, and the others get its movements. An Atari ST's is steered
to the pointer's place, but the others can drift from it where theirs stops at the edge of the screen. The status bar
pauses the machine, which stays paused until the person resumes it, and gives the picture the whole screen, as Alt+Enter
does. The screen's menu has **Copy Screen Text**, **Copy Picture** and **Full Screen** beside Paste.

The arrow keys and numeric keypad, and game controllers, are also the joysticks of the machines that have them
(`JoystickPorts`), when the status bar's **Joystick** is on. A file opened turns the keys on where most games read
switches, and leaves them the arrows on a Color Computer, a Dragon, a BBC Micro, the IBM PCs, the PCjr and the Tandy
1000s, as most programs there read the arrows as keys. On the VIC-20, the 128, the Color Computers, the Dragons and the
BBC Micro B only Desktop reads game controllers; a debug session's `controllers` doesn't.

## Updates

**Settings → About Retrocore** shows the version, and **Check Now** looks for a newer one. **Automatically check** does so
daily or weekly, but is **Never** until it is changed. The person starts everything else:

- When there is a newer version, the card offers it, and the status bar says **Update available**. **Later** there puts it
  off until a look in another run of the app finds it again, and **Skip** on the card until there is a newer one.
- **Update** downloads it while the app goes on. Only what changed is downloaded, when that is possible.
- **Restart to Update** closes the app, installs the version and opens the app again. It can be pressed once the machine
  is stopped, no other window has changes to ask about, and, but for an AppImage, no other Retrocore of the same copy is
  open, as installing would close that one without asking. Changed disks and tapes are asked about first, as on any
  close.

Only an installed copy or an AppImage updates itself. One that was unpacked from a zip or built from the source says so,
and looks for nothing.

The `Desktop` workflow makes what people install, and publishes it when it is asked to. An update downloads what changed
in each release since the copy's; a copy more than ten releases behind downloads the whole app, and so does an AppImage
or a Mac's app the first time.

- **Windows:** `RetrocoreDesktop-win-Setup.exe`, for an x64 computer with AVX2, installs as soon as it is run, needs no
  administrator, and puts the app in `%LOCALAPPDATA%\RetrocoreDesktop` and in the Start menu. It isn't signed yet, so
  Windows may say that it protected the PC: choose **More info**, then **Run anyway**. Windows' Installed apps removes
  the app, and leaves the machines, media and settings.
- **Linux:** `RetrocoreDesktop.AppImage`, for an x64 computer with AVX2, is one file, which runs once it is made
  executable, on a system with glibc 2.38 or later and X11's `libICE` and `libSM`, which a Linux desktop has. It
  replaces itself when it updates. Deleting it removes the app.
- **macOS:** `RetrocoreDesktop-osx-Setup.pkg` installs `Retrocore.app` in Applications, for a Mac with Apple silicon and
  macOS 14 or later. It isn't signed by a developer Apple knows, so macOS says that it was not opened, until **Open
  Anyway** is chosen in System Settings, Privacy & Security. Moving the app to the Trash removes it, and leaves the
  machines, media and settings.

## How it is built

- **Avalonia 12** has the windows, with compiled bindings only and no XAML loaded at run time, as its [Native AOT
  guidance](https://docs.avaloniaui.net/docs/deployment/native-aot) asks. AvaloniaEdit is where the image explorer edits
  text. The icons are VS Code's Codicon font (`src/Retrocore.Desktop/Assets`, with its license); `eject`, which it
  lacks, is drawn in the same style. `tools/New-DesktopIcon.ps1` draws the app's own icon on whole pixels at each size.
- **The screen** is a control that draws the machine's latest frame with Skia on the GPU.
- **SDL3** plays the sound and reads game controllers. At normal speed the player buffers 40 ms of the machine's audio
  before it starts, and makes small changes to the playback rate (at most 0.5%) to hold it there, without changing the
  machine's clock. If the queue passes 250 ms after a device stalls, playback clears and fills again rather than leaving
  the sound far behind the picture.
- **Running.** With no debugger attached the host runs the machine through the debug target's `RunCycles`, which skips
  the tracking that only a debugger shows. At Max it runs whole 4 ms slices and never sleeps, as a sleep lasts as long
  as 15.6 ms at Windows' default timer resolution. The window's calls into the machine step in between slices.
- **Native AOT.** `dotnet publish` builds it native ([Development.md](Development.md#frameworks-native-aot-and-pgo)).
  Linking needs `vswhere.exe` on the PATH (`C:\Program Files (x86)\Microsoft Visual Studio\Installer`), which a plain
  Git Bash does not have.
- **The SDK's archive.** A publish has the SDK's sources, from which the machines' ROMs are built, in one file,
  `Sdk.tar.zst`, in place of the 3,200 files of an `Sdk` folder (`-p:RetrocoreSdkArchive=false` keeps the folder). It is
  an ordinary `.tar.zst`, but each file is a Zstandard frame of its own with an index at the end, so the app reads a
  source without unpacking the rest (`SdkArchive`). Zstandard is the fastest to decompress of what .NET has built in. To
  edit the sources, extract it beside the program, as Windows' `tar -xf Sdk.tar.zst` does: a real `Sdk` folder is used
  instead of the archive. So delete the `Sdk` folder of a download from before the archive when extracting a new one
  over it, or its old sources are used. Don't extract it into the Mac app, whose signature would no longer hold.
  `tools/SdkArchiver` writes the archive, and the publish runs it.
- **The ROM cache.** The app keeps the ROMs it builds in the `RomCache` folder beside the program, so only a machine's
  first start assembles them. They are used only by the same program with the same archive: an update builds them again
  and removes the old ones. With an `Sdk` folder, an edited source's ROM is built again too. The folder can be deleted
  at any time. An AppImage's are in local data, as it can't be written to, and so are a Mac app's, as its signature
  would no longer hold. Where the app may not write to its folder, nothing is kept. Only the app keeps them, but for
  `--benchmark`; the debugger needs more of an assembly than the ROM.
- **The catalog** (`MachineCatalog`) is a second copy of the extension's `machines.ts`, as are its media formats and
  what `startFlow.ts` starts a machine with. `DesktopStartMediaTests` reads those files and fails when the two differ.
- **Crash reports.** An exception that ends the app is first written, with its stack, to a file in the `Crashes` folder of
  local data (`%LOCALAPPDATA%\Retrocore\Crashes` on Windows), which keeps the newest 20. One in work that nothing waited
  for is written there too, and the app goes on.
- **Updates** are [Velopack](https://velopack.io)'s: it installs the app, and replaces its folder or file with a newer
  version's, on Windows the ROM cache with it. `AppUpdates` looks for versions in the files of the repository's latest
  release, or in the folder or at the address that `RETROCORE_UPDATES` names, to try an update. Local data's
  `updates.json` has when it last looked, what it found and which version to skip.
- **`.retrocore` files** open in the published app on Windows: it associates them with itself for the user each time it
  starts, and is the default only when nothing else is. Uninstalling the app ends that. On macOS the app's
  `Info.plist` says that it opens them, and the system hands a file to the running app, or to one it starts.
  A copy that a launcher started takes none.
- **The Mac app** is put together by `tools/Pack-Desktop.ps1`, from `src/Retrocore.Desktop/Mac/Info.plist` and the icon
  that `tools/New-MacIcon.swift` draws. Its identifier, `io.github.jeremykuhne.retrocore`, stays as it is, as macOS keeps
  what it knows of an app under it. The signature is ad hoc: it seals the app, but doesn't say who made it.

## Command line

```text
retrocore-desktop [machine file or image] [options]
```

| Option | What it does |
| --- | --- |
| `--model <id>` | Starts the image in this machine, such as `apple2-iic`, instead of the one it is most likely for. With several, as `cpc6128,cpc464`, in the one its contents say it is for, or else the first that takes it. `retrocore library machines` lists the ids. A machine that does not take the image says so |
| `--launcher` | For a launcher such as ES-DE, with an image or an `.m3u` list of disks: starts it in the [machine kept for that game](#games-started-from-a-launcher), with a black surround |
| `--fullscreen` | Opens in full screen, with the side pane closed. Alt+Enter leaves it |
| `--machine <json>` | Sets up a new quick start from a launch configuration. It does not choose the machine for an image: `--model` does |
| `--start` | Starts the machine as the app opens |
| `--media <image>` | Shows an image in the image explorer |
| `--theme system\|light\|dark`, `--zoom <n>` | The theme, and the zoom in percent |
| `--scale sharp\|fit\|authentic`, `--scanlines`, `--mask grille\|shadow`, `--persistence none\|steady\|short\|long`, `--lcd` | [The picture](#the-picture) |
| `--speed 0\|1\|2\|4\|8` | The machine's speed, 0 for Max |
| `--fast-drives on\|off` | Whether disks and tapes run at Fast [speed](Devices.md#media-speed) |
| `--composition lowLatency\|default` | Avalonia's low-latency DXGI swap chain on Windows, or its default composition, whatever **Settings → Appearance → Low-latency drawing** says |

These check and measure the app, and then it exits:

| Option | What it does |
| --- | --- |
| `--smoke-seconds <n>` | Runs for n seconds after settling, and prints frame times, emulated speed, audio underruns, gate waits, the published frame's age, queued audio and garbage collection, with the rows of the Machine view |
| `--startup-report` | Follows an ordinary start and exits after the first display callback, or the first picture of the machine with `--start`. Its times are milliseconds from the start of the process, with how much of them the ROMs took |
| `--rom-report <id>` | Builds a machine without the window, and prints how long it took, how much of that the ROMs took, how many were built or came from the [cache](#how-it-is-built), and a digest of them to compare with another run's |
| `--benchmark <n>` | Measures the machine without the window, and checks that `RunCycles` ends where stepping does |
| `--tour <folder>` | Walks the window through its views and saves a picture of each, so the look can be checked without a person at the keyboard. It also checks printing to a file on a TRS-80, and a `.d64` opened, crashed and restarted on a 64. `--tour-disk <image>` adds a disk inserted, booted from and stopped |
| `--media-tour <folder>` | Does the same with the image explorer |
| `--basic-tour <folder>` | Does the same with [the BASIC program's window](#the-basic-program), on a machine with a BASIC |
| `--library-tour <folder>` | Does the same with the [libraries](Devices.md#adding-a-library), with a data folder and settings of its own in `places` in that folder |

A failed check ends a tour with exit code 1. Smoke runs neither read nor write the settings. To keep any other run away
from your own, set `RETROCORE_LOCAL_DATA`, `RETROCORE_SETTINGS` and `RETROCORE_DATA_FOLDER`
([the places](MachineFiles.md#the-places)).
