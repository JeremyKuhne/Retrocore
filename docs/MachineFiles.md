# Machine files

Where Retrocore keeps machines, their media and its settings, as files that VS Code and Retrocore Desktop both open and
that you can see, organize, copy and back up. A machine's media, its recovery journal and the history are in
[Devices.md](Devices.md), and libraries of images in [Libraries.md](Libraries.md).

## The places

| Place | Windows | macOS | Linux | Holds | Backed up |
| --- | --- | --- | --- | --- | --- |
| **Roaming settings** | `%APPDATA%\Retrocore\settings.json` | `~/Library/Application Support/Retrocore/settings.json` | `~/.config/Retrocore/settings.json` | preferences both hosts share: the media history's and the starred machines; Retrocore Desktop's own under `desktop` | roams with a roaming profile |
| **Local data** | `%LOCALAPPDATA%\Retrocore\` | `~/Library/Application Support/Retrocore/`, beside the settings | `~/.local/share/Retrocore/` | `locations.json`, the recovery journal, the history, backups, image locks, recent quick starts, where closed machines were | never |
| **Data folders** | `Documents\Retrocore\` by default; more can be added | `~/Documents/Retrocore/` | `~/Documents/Retrocore/`, or `~/Retrocore/` without a Documents folder | machines, their disks, the default library | yes, wherever the user's Documents are backed up |
| **Libraries** | each data folder's `Software\`, and any folder added | | | the user's disk and tape images, with metadata | as their folder is |

The .NET special folders give the first three on every system (`ApplicationData`, `LocalApplicationData`,
`MyDocuments`), and each has a `Retrocore` folder in it. On macOS both of the first two
are `Application Support`, so the settings sit beside local data: macOS has no roaming profile to keep apart from. On
Linux `MyDocuments` is `XDG_DOCUMENTS_DIR`, else `~/Documents`. Unless asked not to verify, .NET gives an empty path for
a folder it cannot read, as a missing one, so `RetrocorePlaces` asks with `SpecialFolderOption.DoNotVerify` and
checks for itself: the data folder falls back to `~/Retrocore/` without a Documents folder, and local data and the
settings are made where .NET names them. Each place has a
variable that moves it, so tests never touch a user's: `RETROCORE_SETTINGS` names the settings file,
`RETROCORE_LOCAL_DATA` local data, `RETROCORE_DATA_FOLDER` the default data folder and `RETROCORE_CACHE` the cache, and
one that is set but empty means the place's default. The debug host, the language server and Retrocore Desktop find them
alike, through [`RetrocorePlaces`](../src/Retrocore.Hosting/RetrocorePlaces.cs), and the language server's
`retrocore/places` answers with them.

**Why Documents.** On Windows, OneDrive's folder backup (Known Folder Move), on by default for most new installs,
backs up Documents, Desktop and Pictures, and nothing under AppData or the user's profile folder itself. Documents is
also where people look. Local AppData holds what churns or belongs to one PC: the history's thousands of small
chunks would keep OneDrive uploading, and a list of folder paths means nothing on another PC.

**Roaming settings hold no paths**, as paths are one PC's: those are in `locations.json`, and the machine files that
Retrocore Desktop shows are named in local data's `desktop.json`.

**The cache**, `RETROCORE_CACHE`, holds original ROM files, test media and the SDK's boot media, by default in
`%USERPROFILE%\Retrocore` ([external files](Development.md#external-files)), which is not the data folder of the same
name in Documents.

## A data folder

```text
Documents\Retrocore\
  Machines\
    Apple IIe for Work\
      Apple IIe for Work.machine.retrocore     the machine; open it in VS Code or Retrocore Desktop
      Disks\                                   disks the machine made: blanks, a dos launch's disk, Save As by default
      Tapes\                                   its recordings
      Cartridges\                              cartridges copied in by Save as Machine
      States\                                  its saved states
    TRS-80 Model I with NEWDOS\
      TRS-80 Model I with NEWDOS.machine.retrocore
      Disks\
  Software\                                    the data folder's library: its disks and tapes
    library.retrocore
    Apple II\
    TRS-80\
```

- **Everything in a data folder is a file a person can open.** Machines are JSON; disks and tapes are ordinary `.woz`,
  `.po`, `.dsk`, `.cas` and `.wav` images. Unsaved changes stay in the recovery journal in local data. A drive that
  serves a folder, as the Model 100's Portable Disk Drive does, refers to the folder as a disk refers to its image, and
  has nothing unsaved, as it writes the folder's files directly. Stores no one browses (the history's chunks, indexes)
  are in local data only.
- **One folder per machine**, with the machine file inside, named as the folder is. Copying, zipping, backing up or
  sharing a machine is one folder, and renaming or moving it cannot part the file from its state. Renaming the machine
  in Retrocore renames both (only the file, when someone put another machine file in its folder); a folder renamed by
  hand still opens, and the machine keeps its name.
- **Subfolders appear when used.** A new machine is its file alone; `Disks\` comes with its first disk.
- A data folder is any folder with a `Machines\` or `Software\` folder in it. A project's repository can be one, so its
  machines are checked in with its code.

## The machine file

`*.machine.retrocore` is JSON that describes the machine, written atomically, and rewritten only when its
configuration changes (a card, a disk inserted, a lock choice), never by running it:

```json
{
  "format": 1,
  "id": "0b7f…",
  "name": "Apple IIe for Work",
  "description": "ProDOS 2.4 with the 3.5 drive and a Mockingboard",
  "machine": "apple2-iie-enhanced",
  "title": { "library": "Masters", "id": "…", "release": "…" },
  "options": { "sound": "mockingboard" },
  "cards": { "4": "mockingboard", "5": "disk35", "6": "diskII16", "7": "blockController" },
  "settings": { "slot4": { "…": true } },
  "media": {
    "disk1":    { "library": "Software", "path": "Apple II/DOS 3.3/dos33.dsk", "sha256": "…", "lock": true },
    "disk2":    { "path": "Disks/Scratch.woz" },
    "disk35d1": { "library": "Software", "path": "Apple II/ProDOS/work.2mg", "sha256": "…" },
    "disk35d2": null,
    "blockController": null
  },
  "copies": [
    { "path": "Disks/Quest 1.dsk", "of": { "library": "Games", "path": "Quest/Quest 1.dsk", "sha256": "…" } }
  ]
}
```

- `id` is the machine's own, made when it is created and kept through renames. A copy of the folder has the same id, so
  give the copy another before running both. It **is the machine's recovery id**: a host launching the file reads it
  there and uses it as a launch's `recoveryId`, so the journal (`Recovery\<id>\`) and a built disk's history, whose id
  is made from the recovery id and the drive, carry on. A quick start kept, and a launch configuration's machine whose
  configuration launches the file from then on, keep the recovery id they had, whatever its form (a GUID, or `desktop-`
  and one), so nothing its journal or history kept is lost; a new machine's is a GUID, as is one saved from a machine
  that keeps launching with its own id, so that saving never makes two machines that share a journal. An id is what a
  journal takes: ASCII letters, digits, `-` and `_`, at most 64.
- The history is not keyed by the machine: a disk's history follows its image's path into any machine that loads it
  (`MediaActions.HistoryId`), and only a built disk's belongs to its machine.
- `machine`, `options` and `run` are a Start Machine setup: the catalog machine, its settings that differ from their
  defaults, and what it runs (a program, a source file, BASIC); `options` is left out when empty, and `run` for a
  machine that runs nothing. The host turns the catalog machine into its own machine and model options, as Start Machine
  does, with the hosts' copy of the catalog, `CatalogMachine`, which a test keeps the same as the extension's. The
  variables a machine file's paths hold (`${workspaceFolder}`, `${userHome}`, `${env:NAME}`) are put in by the host, as
  VS Code puts them in a launch.
- `title` is the [library's title](Libraries.md#in-the-media-library) the machine was started from, by its id and its
  release's, with the `start`'s name when one was chosen, so that the title can lead back to the machine. The library's
  name in it is only for people.
- `launched` is the [game a launcher started](Desktop.md#games-started-from-a-launcher) the machine for, so that its
  next start leads back here: the `image` and its `sha256`, the `part`, which is the image's name in an archive with
  several, the `model`, the images each drive has as the game starts (`media`, by device id), and `retired` once the
  game is to start fresh. Only machines in local data's `Launched\Machines` are looked in for it.
- `cards`, `settings` and `media` are the machine's hardware, as `MachineConfiguration.Capture` writes it: the cards by
  slot, the hardware's switches by row, and each drive's medium by device id, null for an empty drive. `lock` is there
  only where the drive's choice differs from the lock the disk loads with
  ([the default lock](Devices.md#the-default-lock)), and wins over it.
- `copies` are the machine's own copies of an archive's images, each with the image it is `of`, so that image put in
  again is the copy ([archives](Devices.md#archives)). They stay when the disk leaves its drive.
- **Media references** take three forms ([Devices.md](Devices.md#saving) says how each is found and written):
  - **in a library**: the library's name, the path inside it, and the image's SHA-256. Each PC's `locations.json`
    says where the library is, so the machine works on a PC whose library is on another drive. A path that no longer
    resolves is found again by its hash within the library, and the machine file is updated. Several images with one
    hash are named, and none is chosen. A save updates the hash in the saving machine's file and in
    `library.retrocore`; other machines find the image by path first, so their older hash only matters when the path
    breaks;
  - **relative**: to the machine's folder, as its own `Disks/Scratch.woz`, or a repository's `../disks/build.dsk`;
  - **absolute**: anything else, which is one PC's, and reported when it is not there; the drive then has what the
    launch gave it.
- **Unsaved changes are not in the machine file**: they are in the recovery journal in local data.
- **A disk's own choice of history is not in the machine file**: it stays with the disk's history in local data (its
  `medium.json`), so it follows the image into any machine that loads it.
- `format` is the file's version. A newer Retrocore reads older files and writes the newest; an older one opens a newer
  file read-only and says so.
- The file holds no ROMs and no disk contents, so it stays small and readable.

**A machine in use** is recorded in local data, not beside the machine: the journal's `session.json` has the host's
process id and start time, when the session started, the machine's name and whether it ended cleanly, and `journal.lock`
is held open while a session has it. So starting and stopping writes nothing to a synced folder, a crashed session is
told from a running one on the same PC, and a second session of the machine keeps no journal. `session.json` also names
the machine file. Two PCs sharing a machine through OneDrive cannot see each other's sessions: the machine file changes
rarely and conflicts show as OneDrive's conflict copies ([below](#safety-and-sync)), but running one machine on two PCs
at once is not guarded. Copying a machine's folder copies its description and its saved media, not its unsaved changes
or the library images, ROMs and sources it refers to; another PC needs those too.

## Quick starts

A machine that is started without being saved is a **quick start**: a machine file in local data's `Recent\`, not in a
data folder, so throwaway machines do not fill the folder that people browse and back up. They are listed under
**Recent**, with the ten other machines opened last. **Save as Machine...** moves one into the default data folder, or in
Retrocore Desktop the location picked, and it keeps its id, and so its unsaved media. The last ten are kept, and besides them any whose journal keeps anything or
whose folder holds any file but its machine file.

In VS Code, a launch configuration names a machine file with `machineFile` ([its rules](Devices.md#saving)). One without
it keeps its saved machine and recovery id in VS Code's workspace state; **Save as Machine...** makes a machine file of
it and offers to add `machineFile` to the configuration. The **Machines** view lists the machines of every data folder,
every machine file in the workspace and those under Recent. A star is kept by the machine's id in `settings.json`,
so that starring writes nothing in the machine's folder or in a repository.

## Settings and locations

`settings.json`, roaming:

```json
{
  "media": { "history": { "enabled": true, "size": 1024 } },
  "machines": { "starred": ["0b7f…"] },
  "desktop": { "theme": "system", "zoom": 100 }
}
```

Both hosts read `media.history` ([its settings](Devices.md#the-media-history)) and the stars
([SharedSettings.cs](../src/Retrocore.Hosting/SharedSettings.cs)), and keep the keys that they do not write. Retrocore
Desktop's own settings are under `desktop`, which it writes whole. The 30 seconds between the journal's checkpoints are
not a setting; `RETROCORE_CHECKPOINT_SECONDS` changes them for tests.

`locations.json`, local:

```json
{
  "dataFolders": [
    { "path": "C:\\Users\\pat\\Documents\\Retrocore", "default": true },
    { "path": "\\\\nas\\retro" }
  ],
  "libraries": [
    { "path": "D:\\Mirrors\\asimov", "readOnly": true }
  ],
  "romPlaces": [
    { "path": "D:\\MAME\\roms" },
    { "sdk": true }
  ]
}
```

`romPlaces` is the order in which [the ROM library](Roms.md#where-roms-come-from) looks for ROMs.

New machines go in the default data folder. Each data folder's `Software\` is a library without being listed;
`libraries` has the others. Retrocore Desktop's **Settings** changes both lists.

A library's name is how machines refer to it, so making another data folder the default first writes both `Software\`
libraries' names into their `library.retrocore`, and machines still find their disks. A `Software\` made in the new
default later is named for its folder while the old one is still called Software, or by its full path where another data
folder's library has that name. A folder whose library is there but not used, as another has its name, can't become the
default.

## Safety and sync

- Machine files, `library.retrocore` and `locations.json` are written as images are: to a temporary file beside them,
  then moved over, so a failed write leaves them as they were.
- A data folder that is missing, such as one on a server that is off, is listed as unavailable, not removed.
- Nothing of the hosts' own goes in a library but `library.retrocore`: no journals, history, or temporary files beyond a
  save's own. Its index is in local data.
- One machine running on two PCs at once is not guarded against, and OneDrive's conflict copies of a machine file are
  listed as machines like any other.
