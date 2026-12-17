# Backlog: machine files, data folders and libraries

Where Retrocore keeps machines, their media and the user's images, as files Retrocore owns rather than VS Code
state, so VS Code and Retrocore Desktop open the same machines, and users can see, organize and back them up.

**Status:** proposed 2026-11-14 and revised the same day after two reviews; the
[decisions](#decisions-agreed-2026-11-14) were agreed on 2026-11-14. Reviewed against the code on 2026-12-10 and
[revised](#revised-2026-12-10), after [saving media back to images](MediaPersistence.md) built its phases 1 to 5
and Retrocore Desktop became the standalone emulator. No machine file, data folder or library is built yet;
local data, roaming `settings.json`, and a machine in use recorded in local data are, as the media plan and Retrocore
Desktop needed them ([what there is](#what-there-is)). The media plan's sixth phase is this plan's
[fourth](#phases). The review's [questions were decided](#decided-2026-12-11) on 2026-12-11: phase 1 now follows
Retrocore Desktop's `Retrocore.Hosting` library, and AppleSharp was to be retired, which was done on
2026-12-13. [Phases 1 and 2](#phases), the places and the machine file, were built on 2026-12-14: a launch,
the off machine and a project target run a machine file and write it as its cards and media change. [Phase 3](#phases)
was built the same day: the language server's machine library, the extension's Machines view, quick starts, stars
and Save as Machine..., and VS Code's media history settings kept in step with `settings.json`'s. [Phase 6](#phases),
Retrocore Desktop on machine files, was built on 2026-12-15.

## What there is

| What | Where it is kept now |
| --- | --- |
| A launch configuration's saved machine (its cards, their settings and its media) | VS Code's workspace state, `retrocore.savedMachine:<name>`, with a fingerprint of its hardware options ([savedMachine.ts](../../extension/src/savedMachine.ts)); a project launch's name includes its target |
| A launch configuration's recovery id, which names its journal | workspace state, `retrocore.recoveryId:<folder>\|<name>`, made the first time it launches, unless the configuration gives `recoveryId`; `retrocore.recoveryOwner:<id>` remembers whose each id is |
| The machine shown while off, and a setup changed while off | workspace state, `retrocore.offMachine` and `retrocore.lastSetup` ([offMachine.ts](../../extension/src/offMachine.ts)), with `retrocore.recoveryTarget:<id>` for a journal's machine; since phase 3 Start Machine's machines are recent quick starts, machine files of their own |
| Favorites: a setup (catalog machine, settings, what it runs), a name, a description and a saved machine | the `retrocore.favorites` setting, user or workspace, until phase 3 replaced it with machine files and the Machines view ([machineFiles.ts](../../extension/src/machineFiles.ts)), their stars in `settings.json` |
| The media history's settings | VS Code's `retrocore.media.history.enabled` and `size`, which the extension sends to the hosts with its requests and keeps in step with `settings.json`'s `media.history`; Retrocore Desktop reads that as it starts and writes it from its Settings view, since phase 6 |
| Retrocore Desktop's settings, its machine shown, and the machines set aside | Its settings in Retrocore's roaming `settings.json`, under `desktop` ([DesktopSettings.cs](../../src/Retrocore.Desktop/DesktopSettings.cs)); since phase 6 its machines are machine files, the one shown and those set aside named in local data's `desktop.json` ([DesktopMachines.cs](../../src/Retrocore.Desktop/DesktopMachines.cs)); until then `desktop` held `machine`, `machineState`, `recoveryId` and `setAside` |
| Local data: the recovery journal (`Recovery\`), the media history (`History\`), each image's one backup (`Backups\`) and the image locks (`Locks\`) | `%LOCALAPPDATA%\Retrocore\`, or `RETROCORE_LOCAL_DATA` ([RetrocorePlaces.cs](../../src/Retrocore.Hosting/RetrocorePlaces.cs), which [LocalData.cs](../../src/Retrocore.Hosting/LocalData.cs) uses) |
| Fetched ROM dumps, test images and the SDK's boot media | `RETROCORE_CACHE`, by default `%USERPROFILE%\Retrocore` ([BootMedia.cs](../../src/Retrocore.Hosting/Project/BootMedia.cs), [ExternalTestData.cs](../../tests/Retrocore.Tests/ExternalTestData.cs), [MachineLoopCase.cs](../../tests/Retrocore.Perf/MachineLoopCase.cs) take it from [RetrocorePlaces.cs](../../src/Retrocore.Hosting/RetrocorePlaces.cs); the `tools\` scripts each work it out) |

The debug host and the language server are one executable, `Retrocore.Debug`; it and Retrocore Desktop reference
`Retrocore.Hosting`, so the three hosts already share `LocalData`, `RecoveryJournal` and `MediaHistory`.

A machine's state is still VS Code's, per workspace and invisible, or Retrocore Desktop's, one machine at a time:
neither host can open the other's, another workspace cannot see it, and a user cannot back it up or copy it to
another PC.

## The places

| Place | Windows | macOS | Linux | Holds | Backed up |
| --- | --- | --- | --- | --- | --- |
| **Roaming settings** | `%APPDATA%\Retrocore\settings.json` | `~/Library/Application Support/Retrocore/settings.json` | `~/.config/Retrocore/settings.json` | preferences both hosts share: display, history, what stop does; Retrocore Desktop's own under `desktop` | roams with a roaming profile |
| **Local data** | `%LOCALAPPDATA%\Retrocore\` | `~/Library/Application Support/Retrocore/`, beside the settings | `~/.local/share/Retrocore/` | `locations.json`, the recovery journal, the history, backups, image locks, recent quick starts | never |
| **Data folders** | `Documents\Retrocore\` by default; more can be added | `~/Documents/Retrocore/` | `~/Documents/Retrocore/`, or `~/Retrocore/` without a Documents folder | machines, their disks, the default library | yes, wherever the user's Documents are backed up |
| **Libraries** | each data folder's `Software\`, and any folder added | | | the user's disk and tape images, with metadata | as their folder is |

The .NET special folders give the first three on every system (`ApplicationData`, `LocalApplicationData`,
`MyDocuments`), which is where the code already puts the roaming settings and local data. On macOS both of the first two
are `Application Support`, so the settings sit beside local data: macOS has no roaming profile to keep apart from. On
Linux `MyDocuments` is `XDG_DOCUMENTS_DIR`, else `~/Documents`. Unless asked not to verify, .NET gives an empty path for
a folder it cannot read, as a missing one, so `RetrocorePlaces` asks with `SpecialFolderOption.DoNotVerify` and
checks for itself: the data folder falls back to `~/Retrocore/` without a Documents folder, and local data and the
settings are made where .NET names them. Before it, `LocalData.Root` and `DesktopSettings.DefaultPath` used the default
option, so on a Linux account with no `~/.local/share` or `~/.config` they became relative paths. Each place has a
variable that moves it, so tests never touch a user's: `RETROCORE_SETTINGS` names the settings file,
`RETROCORE_LOCAL_DATA` local data, `RETROCORE_DATA_FOLDER` the default data folder and `RETROCORE_CACHE` the cache, and
one that is set but empty means the place's default. The debug host, the language server and Retrocore Desktop find them
alike, through one class; the extension is to ask the language server (`retrocore/places`) rather than working them out
itself.

**Why Documents.** On Windows, OneDrive's folder backup (Known Folder Move), on by default for most new installs,
backs up Documents, Desktop and Pictures, and nothing under AppData or the user's profile folder itself. Documents is
also where people look. Local AppData holds what churns or belongs to one PC: the history's thousands of small
chunks would keep OneDrive uploading, and a list of folder paths means nothing on another PC.

**Roaming settings hold no paths**, as paths are one PC's: those are in `locations.json`. Retrocore Desktop's
`desktop.machine`, `machineState` and `setAside` held paths; they left `settings.json` when it moved onto machine files
([phase 6](#phases)), and the machine files it shows are named in local data's `desktop.json`.

`RETROCORE_CACHE` keeps working, and keeps its default, `%USERPROFILE%\Retrocore` ([decided
2026-12-11](#decided-2026-12-11)), though a user then has a `Retrocore` folder in their profile beside the one in
Documents. Moving it would change over 100 places (the debug host's ROM and boot-media lookups, the tests'
`ExternalTestData`, the `tools\` fetch and test scripts, `.vscode/launch.json`, the extension's `package.json` and the
machines' docs), and users' caches hold the fetched dumps. Every host finds it through `RetrocorePlaces`, so a later
move is one change.

## A data folder

```text
Documents\Retrocore\
  Machines\
    Apple IIe for Work\
      Apple IIe for Work.machine.retrocore     the machine; open it in VS Code or Retrocore Desktop
      Disks\                                   disks the machine made: blanks, a dos launch's disk, Save As by default
      Tapes\                                   its recordings
      Unsaved\                                 a copy of its unsaved media after a clean stop, for backup
      Snapshots\                               later: whole-machine snapshots
    TRS-80 Model I with NEWDOS\
      TRS-80 Model I with NEWDOS.machine.retrocore
      Disks\
  Software\                                    the data folder's library: its disks and tapes
    library.retrocore
    Apple II\
    TRS-80\
  ROMs\                                        its ROM library
    library.retrocore
```

- **Everything in a data folder is a file a person can open.** Machines are JSON; disks and tapes are ordinary `.woz`,
  `.po`, `.dsk`, `.cas` and `.wav` images, but for `Unsaved\`, which holds the journal's own snapshots
  ([below](#the-unsaved-mirror)). A drive that serves a folder, as the Model 100's Portable Disk Drive does, refers to
  the folder as a disk refers to its image, and has nothing unsaved, as it writes the folder's files directly. Stores no
  one browses (the history's chunks, indexes) are in local data only.
- **One folder per machine**, with the machine file inside, named as the folder is. Copying, zipping, backing up or
  sharing a machine is one folder, and renaming or moving it cannot part the file from its state. Renaming the machine
  in Retrocore renames both (only the file, when someone put another machine file in its folder); a folder renamed by
  hand still opens, and the machine takes the folder's name.
- **Subfolders appear when used.** A new machine is its file alone; `Disks\` comes with its first disk.
- A data folder is any folder with a `Machines\` or `Software\` folder in it. A project's repository can be one, so its
  machines are checked in with its code.

### The `Unsaved\` mirror

What a machine changed and did not save is kept in its recovery journal in local data ([the media
plan](MediaPersistence.md#the-recovery-journal)), as built: `Recovery\<id>\`, with `session.json`, numbered snapshots in
`Media\` that are never rewritten, and `journal.json`, which names each disk's latest snapshot with its drive, image,
baseline and codec. After a clean stop the language server or Retrocore Desktop, not the stopping session, copies the
snapshots `journal.json` names into `Unsaved\`, and writes `unsaved.json` beside them: the same entries, with the
machine's id, the PC that wrote it, the journal's revision and each copy's SHA-256. So a backup of the machine's folder
has them.
- The copy does not open the journal. `RecoveryJournal.Open` holds `journal.lock` unshared even when it does not
  claim the journal, and a launch that cannot take the lock within a moment keeps no journal, which a long copy of
  large snapshots could cause. Instead, as snapshots are never rewritten, the copy reads `journal.json` without the
  lock, copies what it names, and reads `journal.json` again; a commit meanwhile, or a snapshot removed after one,
  starts it over.
- The snapshots stay in the journal's formats. Most are ordinary images (WOZ2, 2MG, DMK, G64, ATR, CAS, UEF, TAP, WAV,
  the TPDD's `.pdd1` and `.pdd2`, the Altair's raw disk), though the journal names every file but its WOZ2, 2MG, G64 and
  TAP snapshots by the snapshot's kind (`.atari-disk`, `.acorn-tape`, `.altair-dsk`), so the mirror gives each its
  image's extension. Some media have no lossless standard format and use Retrocore's own: the Apple-1's and the Model
  100's half cycles, and the Commodores' tape pulses. `unsaved.json` names each one's kind.
- A copy is written beside the old one and then replaces it, so a mirror is never half one stop's and half another's.
- On a PC whose journal keeps no unsaved media for the machine, the mirror is its unsaved state: starting the machine
  makes a journal from it, under the machine's id, before the session claims it.
- A machine inside a git repository is not mirrored, so running it never changes the repository; nor is one whose folder
  holds another machine file, as the folder is not its own; nor, by `media.mirrorUnsaved`, or a `settings.json` that
  cannot be read, is any machine.

#### Whose a copy is, and what a crash leaves

As built ([`UnsavedMirror`](../../src/Retrocore.Hosting/UnsavedMirror.cs)). The rule every step keeps: **a PC's
unsaved media are always whole in at least one place it reads, its journal or a copy it has not taken, and a step
that cannot tell which is left undone and said, never guessed.** No clock decides; each PC keeps, beside its journal,
`pc.json`'s id in local data and `shared.json`: the revision of the copy it last wrote or took, the revision of its
journal then, and when, by its own clock.

- **Whose:** a copy is another PC's not yet taken (*pending*) when its `writer` is another PC and its `revision` is
  not `shared.json`'s. A pending copy is never replaced or removed by this PC. A copy is *current* when it is of the
  journal as it is, or is the one `shared.json` names while the journal is still at `shared.json`'s journal revision;
  a current copy is not written again.
- **Taking in:** a launch takes a pending copy whole, as each file's SHA-256 says, when this PC's journal keeps no
  disks, or is still at `shared.json`'s journal revision and the copy's `base` is `shared.json`'s copy (the other PC
  took this PC's copy and went on). Anything else is left and said. The decision is checked again under
  `journal.lock`, so a session that took the journal meanwhile wins.

What is on disk if the process dies right after each step, and what comes next. A copy's files and `unsaved.json`
are flushed to the disk before it replaces the old one, as the journal's are, so a power cut leaves one or the other.

| Step | Left on disk | Then |
| --- | --- | --- |
| Mirror: copy into `Unsaved.<guid>.writing` | `Unsaved` as it was, and a folder nothing reads | the next stop copies again |
| Mirror: move `Unsaved` to `Unsaved.<guid>.old` | no `Unsaved`; the old copy, this PC's own or taken, in `.old` | the next stop writes a new one, one naming nothing when the journal keeps nothing; `.old` is left |
| Mirror: `.old` was not what was seen (a sync meanwhile), before it is moved back | another PC's copy in `.old` only | a known limit, below |
| Mirror: move `.writing` to `Unsaved` | the new copy, a leftover `.old`, `shared.json` as before | the copy is of the journal, so current; another PC takes it as usual |
| Mirror: write `shared.json` | as intended | |
| Take: write the snapshots into `Media\` | snapshots no journal names | the copy is still pending; the next launch takes it again |
| Take: write a clean `session.json` | the session ended cleanly, the journal as it was | the next launch takes the copy again |
| Take: move the new `journal.json` in, naming the copy it was taken from | the journal holds the copy's media; `shared.json` as before | the next launch, or the session that opens the journal, finds the journal names the pending copy and keeps that it was taken |
| Take: write `shared.json` | as intended, the replaced journal's snapshots perhaps not yet removed | snapshots no journal names are left |

A take that fails before its journal is in leaves the journal as it was; one whose `shared.json` cannot be written
after is kept by the next launch or open, as after a crash. A launch leaves the copy, and says why, while a session has
the journal, while a crashed session's media are offered, or when the journal changed under the lock.

Concurrency:

- In one process, one mirror or take of a machine at a time.
- A take holds `journal.lock`; a mirror does not, so a launch is never kept waiting on a long copy, and instead reads
  `journal.json` before and after copying and starts over when it changed.
- A mirror writes `shared.json` only while the journal is still at the revision it copied.
- A copy that syncs in while a mirror replaces `Unsaved` is caught when the old folder, once moved aside, is not the
  one seen, and moved back; one that arrives after the new copy is in place is the sync's own conflict, which sync
  tools keep as a second file.

Known limits, none of which loses media, as each PC's stay in its journal:

- A take in another process that lands between a mirror's last look at the journal and its `shared.json` leaves
  `shared.json` naming this PC's copy; the other PC's then looks pending again, and the next launch leaves it and says
  so. Only a sync conflict can bring this about, as the folder is looked at again after it is moved aside.
- A mirror that ends between moving a folder that synced in aside and moving it back, or whose move back fails as the
  sync makes `Unsaved` again, leaves that copy in `Unsaved.<guid>.old`, which the error names. The other PC keeps its
  journal, and the two PCs then each find the other's copy pending until one saves or discards.
- A `shared.json` that cannot be written at the take nor at any open before the session's first commit leaves the
  copy pending, said at each launch while the journal keeps media; once this PC saves or discards them all, the next
  launch takes the copy again, and the disks come back as unsaved against images saved since, which their baselines
  show. Keeping the copy's name in the journal past a commit would instead let a later mirror skip its changes.
- Every PC's empty journal has the same revision, so a copy naming nothing may match this PC's `shared.json` and not
  be taken; and two installs that share local data, as a copied profile, share one PC id and so do not see each
  other's copies as another PC's.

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
  "options": { "sound": "mockingboard" },
  "cards": { "4": "mockingboard", "5": "disk35", "6": "diskII16", "7": "blockController" },
  "settings": { "slot4": { "…": true } },
  "media": {
    "disk1":    { "library": "Software", "path": "Apple II/DOS 3.3/dos33.dsk", "sha256": "…", "lock": true },
    "disk2":    { "path": "Disks/Scratch.woz" },
    "disk35d1": { "library": "Software", "path": "Apple II/ProDOS/work.2mg", "sha256": "…" },
    "disk35d2": null,
    "blockController": null
  }
}
```

- `id` is the machine's own, made when it is created and kept through renames; a copied machine gets a new id the first
  time Retrocore sees both copies. It **is the machine's recovery id**: a host launching the file reads it there and
  uses it as today's `recoveryId`, so the journal (`Recovery\<id>\`) and a built disk's history, whose id is made from
  the recovery id and the drive, carry on. A quick start kept, and a launch configuration's machine whose
  configuration launches the file from then on, keep the recovery id they had, whatever its form (a GUID, or
  `desktop-` and one), so nothing its journal or history kept is lost; a new machine's is a GUID, as is one saved from
  a machine that keeps launching with its own id, so two machines never share a journal. An id is what a journal takes today: ASCII letters, digits, `-` and `_`, at most 64.
- The history is not keyed by the machine: a disk's history follows its image's path into any machine that loads it
  (`MediaActions.HistoryId`), and only a built disk's belongs to its machine.
- `machine`, `options` and `run` are a Start Machine setup: the catalog machine, its settings that differ from their
  defaults, and what it runs (a program, a source file, BASIC); `options` is left out when empty, and `run` for a
  machine that runs nothing. The host translates the catalog machine to its own machine and model options, as Start
  Machine does now, with the hosts' copy of the catalog, `CatalogMachine`, which a test keeps the same as the
  extension's ([decided 2026-12-14](#decided-2026-12-14)). The variables a machine file's paths hold
  (`${workspaceFolder}`, `${userHome}`, `${env:NAME}`) are put in by the host, as VS Code puts them in a launch.
- `cards`, `settings` and `media` are today's saved machine, as `MachineConfiguration.Capture` writes it: the cards by
  slot, the hardware's switches by row, and each drive's medium by device id, null for an empty drive. `lock` is there
  only where the drive's choice differs from the lock the disk loads with
  ([the default lock](MediaPersistence.md#write-protection)), and wins over it.
- **Media references** take three forms:
  - **in a library**: the library's name, the path inside it, and the image's SHA-256. Each PC's `locations.json`
    says where the library is, so the machine works on a PC whose library is on another drive. A path that no longer
    resolves is found again by its hash within the library, and the machine file is updated. Several images with one
    hash are offered, never chosen silently. A save updates the hash in the saving machine's file and in
    `library.retrocore`; other machines find the image by path first, so their older hash only matters when the path
    breaks;
  - **relative**: to the machine's folder, as its own `Disks/Scratch.woz`, or a repository's `../disks/build.dsk`;
  - **absolute**: anything else, which is one PC's, and reported when it is not there, as a saved machine's gone
    image is today (`MachineConfiguration.Restore` says it no longer exists, and the drive keeps what the launch gave
    it).
- **Unsaved changes are not in the machine file**: they are in the recovery journal, and in the `Unsaved\` mirror on a
  PC whose journal keeps no unsaved media for the machine, or is still as the copy the mirror came from. A missing
  recovered copy keeps its entry and asks, rather than inserting the original in its place.
- **A disk's own choice of history is not in the machine file**: it stays with the disk's history in local data (its
  `medium.json`), as built, so it follows the image into any machine that loads it
  ([decided 2026-12-11](#decided-2026-12-11)).
- `format` is the file's version. A newer Retrocore reads older files and writes the newest; an older one opens a newer
  file read-only and says so.
- The file holds no ROMs and no disk contents, so it stays small and readable.

**A machine in use** is recorded in local data, not beside the machine, as built: the journal's `session.json` has
the host's process id and start time, when the session started, the machine's name and whether it ended cleanly, and
`journal.lock` is held open while a session has it. So starting and stopping writes nothing to a synced folder, a
crashed session is told from a running one on the same PC, and a second session of the machine keeps no journal.
Machine files add the machine file's path to `session.json`. Two PCs sharing a machine through OneDrive cannot see
each other's sessions: the machine file changes rarely and conflicts show as OneDrive's conflict copies
([below](#safety-and-sync)), but running one machine on two PCs at once is not guarded. Copying a machine's folder
copies its description and its mirrored unsaved media, not the library images, ROMs and sources it refers to; another
PC needs those too.

## Libraries

A library is a folder of images, organized however its owner likes, with one `library.retrocore` at its root:

```json
{
  "format": 1,
  "name": "Software",
  "id": "5d2c…",
  "items": {
    "Apple II/Games/Lode Runner.woz": {
      "sha256": "…",
      "title": "Lode Runner", "publisher": "Brøderbund", "year": 1983,
      "hardware": { "machines": ["apple2-ii", "apple2-iiplus", "apple2-iie"], "memory": 48 },
      "boots": true,
      "tags": ["game"]
    }
  }
}
```

- **Metadata comes from the images first.** A WOZ's META chunk has the title, publisher, year and the machines it
  requires; a 2MG has a comment; a disk's catalog says its filesystem and volume. `library.retrocore` keeps only what
  the user adds or corrects. Retrocore never rewrites an image to hold metadata.
- **One file per library**, keyed by path and hash, not a file beside every image, so the library's folders stay as
  the user made them.
- **Finding images.** Inserting a disk offers the libraries' images the drive takes and the machine runs, by title,
  tag or folder, as well as the open dialog. The folders are not what decides it.
- **Reading little.** Retrocore indexes a library in local data, by each image's path, size and date, and reads an
  image only when it is new or changed. Browsing a library reads the index and `library.retrocore`, never the
  images, so OneDrive's files-on-demand placeholders stay in the cloud until a disk is inserted.
- **Read-only libraries**, such as a mirror of an archive, are marked so in `locations.json`; their images are
  read-only images, which load locked and save only as new files, as an image in the cache does today
  (`MediaActions.IsReadOnlyImage`); the `readOnly` answer (`DeviceJson`) gains the reason `library`.
- **Locked libraries.** A library can be set to load its disks locked (`"loadLocked": true` in `library.retrocore`),
  for master disks; the machine can still unlock one. This is the library's lock the media plan's phase 4 left here:
  it joins the source-aware default lock where the host records a disk's source (`MediaActions.Register`).
- **Why `Software`.** It is what people put there (games, DOS masters, programs), and it does not read as pictures,
  as `Images` would beside screen pictures Retrocore saves. The folders inside it are the user's.
- **Names are unique.** A library's name is how machines refer to it; two libraries of one name are reported and the
  second is not used until one is renamed. Each data folder's `Software\` is named for its data folder when it is not the
  default one.
- **ROM libraries** are libraries of ROM dumps (`"kind": "roms"`), found by SHA-256. A machine needing a dump looks in
  them before `RETROCORE_CACHE`; a launch's explicit paths still win.

## Settings and locations

`settings.json`, roaming:

```json
{
  "media": { "history": { "enabled": true, "size": 1024 }, "checkpointInterval": 30, "onSessionEnd": "keep", "mirrorUnsaved": true },
  "display": { "monitor": "color" },
  "desktop": { "theme": "system", "zoom": 0 }
}
```

Retrocore Desktop writes this file, keeping the keys outside `desktop` as they were, and keeps its own settings
under `desktop`, which it writes whole. VS Code keeps its `retrocore.media.history.*` in step with `media.history`
([below](#settings-and-locations)) and sends them to the hosts with the extension's requests; Retrocore Desktop reads
`media.history` as it starts and writes it from its Settings view (phase 6), and the checkpoint's interval is the hosts'
own (30 seconds, or `RETROCORE_CHECKPOINT_SECONDS` for tests).

`locations.json`, local:

```json
{
  "dataFolders": [
    { "path": "C:\\Users\\pat\\Documents\\Retrocore", "default": true },
    { "path": "\\\\nas\\retro" }
  ],
  "libraries": [
    { "path": "D:\\Mirrors\\asimov", "readOnly": true }
  ]
}
```

Libraries in data folders are found by looking; `libraries` adds the others. New machines go in the default data folder.
Local data holds `Recovery\`, `History\`, `Backups\` and `Locks\`, as built, and `Recent\` beside them.

In VS Code, the shared settings are also VS Code settings (`retrocore.media.*`), so the Settings editor, the gear
and the clock show and change them. The extension keeps the two in step at the user level, both ways, against a
**merge base**: the value both last agreed on, which it keeps for each setting.
- One side differs from the base: that side changed, and its value is written to the other.
- Both differ: the newer change wins, by the shared file's time and the time the extension saw VS Code's change;
  where VS Code's time is unknown, as for a change made while the extension was not running (Settings Sync applying
  one at start among them), VS Code's value wins and the other is reported once.
- A value is written only when it differs, so neither write sets off the other again.
- A workspace value applies in that workspace only and is never written to the shared file. The clock and the gear
  change a setting at the scope its value comes from, as they already do in VS Code.

Built in phase 3 for the two shared settings VS Code has, `retrocore.media.history.enabled` and `size`
([sharedSettings.ts](../../extension/src/sharedSettings.ts)), the merge base kept in the extension's global state and
the times VS Code's changes were seen held for the session only. The language server reads and writes the file for it
(`retrocore/settings/get` and `set`, [`SharedSettings`](../../src/Retrocore.Hosting/SharedSettings.cs)), holding
`settings.json.lock`, so with the language server off the two are not kept in step. VS Code's change counts as unknown
in time when it was made while the extension was not running, as when Settings Sync applied it before the extension
started, or was not yet in step when VS Code last closed; one made while it runs is timed as the extension sees it, for
that session only. A VS Code user value the setting cannot be is left out both ways; a value in the file it cannot be is
read as none, VS Code's default. The other `media` settings above have no VS Code setting yet.

## The hosts

- **The debug host and the language server** read `settings.json` and `locations.json` themselves, and resolve media
  references, so the extension passes a machine file's path, not its contents. A launch's **`machineFile`** option
  names it; `machine` keeps its meaning, the debug host's machine id, so existing launch configurations are unchanged:

  ```json
  { "type": "retrocore", "request": "launch", "name": "Work", "machineFile": "${workspaceFolder}/Work/Work.machine.retrocore" }
  ```

  The machine file gives the hardware, media and recovery id. The launch adds the debugger's own options
  (`stopOnEntry`, a `source` or `program`), and a hardware option it also sets wins for that launch only and is not
  written back. A launch with both `machineFile` and `machine` is an error unless they agree, and so is one with both
  `machineFile` and a `recoveryId` that differs from the file's id. The host writes the machine file as its
  configuration changes, which replaces the saved machine in workspace state. A project target names one with
  `machineFile` too ([the SDK plan](Sdk.md)).
- **The extension.** The Favorites view becomes the **Machines** view: the machines in every data folder and every
  machine file in the workspace, grouped by data folder and workspace, with a star marking the ones starred. A star is
  kept by the machine's id in the roaming `settings.json` (`machines.starred`), so starring writes nothing into the
  machine's folder or a repository, and Retrocore Desktop can show it ([decided 2026-12-14](#decided-2026-12-14)).
  Starting one launches it; the Machine and Drives views show it, running or off, as they do now. **New Machine...** is
  Start Machine's setup saved as a machine file.
- **Quick starts.** Start Machine without saving still works, and keeps the machine in local data
  (`Recent\`), not in a data folder, so throwaway machines do not fill the folder people browse and back up. The
  Machines view lists the last 10 under **Recent**, each with **Save as Machine...**, which moves it, with its unsaved
  media, into the default data folder. When a quick start stops with changed media, the stop notice adds **Save as
  Machine...**, since local data is not backed up. Starting an eleventh drops the oldest, unless its journal keeps
  anything; those wait until saved or discarded.
- **Retrocore Desktop** ([its plan](Desktop.md)) opens `.machine.retrocore` files, by file association and from its own
  list of the data folders' machines and the recent quick starts, and writes them as the debug host does. Its Start
  Machine is a quick start, and so are the machine it shows and those it sets aside unless saved
  ([decided 2026-12-11](#decided-2026-12-11)), each with its recovery id, in place of the `desktop.machine`,
  `machineState`, `recoveryId` and `setAside` it kept in `settings.json` before phase 6, which are not carried over
  ([decided 2026-12-14](#decided-2026-12-14)); a `--machine` start is a new quick start, not a match of one before.
- **AppleSharp** did not move onto machine files: it was retired on 2026-12-13
  ([decided 2026-12-11](#decided-2026-12-11)).

## Moving to it

Nothing is moved ([decided 2026-12-14](#decided-2026-12-14)): Retrocore has not been released, so there are no users'
favorites, saved machines or Retrocore Desktop machines to carry over. The Machines view replaces the Favorites view
and the `retrocore.favorites` setting outright, and Retrocore Desktop's machines become recent quick starts from its
first start with machine files, without reading the old keys. A launch configuration without `machineFile` keeps its
saved machine and recovery id in workspace state, as now; **Save as Machine...** makes a machine file of it and offers
to add `machineFile` to the configuration, which makes the link explicit in `launch.json`; the file keeps the
configuration's recovery id only then, as the configuration no longer launches with it.

## Safety and sync

- Machine files, `library.retrocore` and `locations.json` are written as images are: to a temporary file beside them,
  then moved over, so a failed write leaves them as they were.
- OneDrive's conflict copies (`name-PC.machine.retrocore`) are shown as machines of their own, marked as conflicts,
  so the user can pick one; a machine file that changed on disk while open is reloaded, or reported when the open
  machine also changed.
- A data folder that is missing (a NAS offline) is shown dimmed with its machines unavailable, not removed.
- A writable library gets no state of the hosts' own but `library.retrocore`: no journals, history, thumbnails or
  temporary files beyond a save's own. Its images are saved when the user saves them, as the
  [media persistence plan](MediaPersistence.md#saving) lets any writable source be, and the save updates the image's
  hash in `library.retrocore`. Nothing at all is written into a read-only library; its index is in local data.

## Tests

- **Places.** On a test file system with Windows, macOS and Linux special folders, each host resolves the same
  settings, local data and default data folder; the Windows places are the ones the code uses today, so existing
  journals, histories and Desktop settings are found; Linux without a Documents folder takes `~/Retrocore/`;
  `RETROCORE_CACHE` and its default still work as they do.
- **Machine files.** Read and write round trip by digest; a machine launched from its file lists the same hardware
  and devices as the launch configuration it came from (`tools/Test-OffMachine.mjs` covers this off and running); a
  newer `format` opens read-only; a launch from a file keeps its journal under the file's id.
- **References.** A library moved to another drive resolves through `locations.json`; an image moved within its
  library is found by hash and the file updated; a missing absolute path is reported.
- **Libraries.** Metadata from a WOZ META chunk and a 2MG comment; browsing reads no image bytes (a file system that
  counts reads); a read-only library's image is a read-only image; a locked library's disk loads locked and can be
  unlocked.
- **In use.** Built: of two hosts launching one machine only the first keeps its journal, and a crashed session is
  offered for recovery by its launch configuration's name (`Test-RecoveryDap.mjs`, `RecoveryJournalTests`). With
  machine files, a crashed session names its machine file.
- **Settings in step.** A change on either side reaches the other once; both changed keeps the newer, and VS Code's
  when its time is unknown, as for a change made while the extension was not running (Settings Sync's at start among
  them); a workspace value stays out of the shared file; Retrocore Desktop's `desktop` settings are kept.
- **Launches.** `machine` alone behaves as today; `machineFile` launches the file; both, disagreeing, are an error, as
  is a `recoveryId` other than the file's; a launch's hardware option overrides the file for that launch and is not
  written back.
- **Mirror.** A machine inside a git repository is not mirrored; one outside is mirrored after a clean stop and not
  after a crash; a mirror on a PC with no journal starts the machine with its media, changed.
- **Recent.** The eleventh quick start drops the oldest, but not one whose journal keeps anything; Save as Machine...
  moves its unsaved media with it; Retrocore Desktop's machine and those it sets aside are recent quick starts with
  their journals.

## Phases

1. **The places, in `Retrocore.Hosting`.** Builds on Retrocore Desktop's
   [phase 1](Desktop.md#phase-1-the-shared-host-library), built 2026-12-13: `Retrocore.Hosting`, the library of what
   the debug host and Retrocore Desktop both need, with `LocalData`, the journal and the history in it
   ([decided 2026-12-11](#decided-2026-12-11)). One class there, `RetrocorePlaces`, gives the roaming settings file,
   local data, the default data folder and the cache, from the special folders and each place's variable, through a
   small `PlaceFolders` record of the folders and variables it reads, so a test gives it Windows', macOS's or Linux's.
   `LocalData.Root`, `DesktopSettings.DefaultPath`, `BootMedia.CacheDirectory`, the tests' `ExternalTestData.Root` and
   the performance tests' `MachineLoopCase` come from it rather than each working out their own; the cache keeps its
   default, and making them one makes an empty `RETROCORE_CACHE` mean the default for the tests, as it already does for
   the debug host. `Locations` reads and writes `locations.json` (data folders and libraries) atomically, keeping what
   it does not know. The language server answers `retrocore/places` with them, for the extension. Tests:
   `RetrocorePlacesTests`, for each system's places, the variables, Linux without a Documents folder, the Windows
   places unchanged, and the cache's default; `LocationsTests`, for the round trip, an atomic write that fails and keys
   kept. Done when the debug host, the language server and Retrocore Desktop resolve every place through
   `RetrocorePlaces`, with those tests, and no existing journal, history, backup or Desktop setting moves on Windows.

   **Built 2026-12-14.** `RetrocorePlaces` and its `PlaceFolders`, and `Locations` with its `DataFolderLocation` and
   `LibraryLocation` entries, are in `src/Retrocore.Hosting`; the places above come from `RetrocorePlaces.Current`.
   The settings and the default data folder gained variables of their own, `RETROCORE_SETTINGS` and
   `RETROCORE_DATA_FOLDER`. `retrocore/places` answers with `settings`, `localData`, `cache`, `locations` (the file),
   `dataFolder` (`RETROCORE_DATA_FOLDER`, else the one `locations.json` marks as the default, else the built-in one),
   `dataFolders` and
   `libraries`, and with `locationsError` for a `locations.json` it cannot read; `tools/Test-OffMachine.mjs` checks the
   answer. Nothing writes `locations.json` yet, and the extension does not ask yet: later phases do. The `tools\`
   scripts still work out the cache themselves.
2. **The machine file.** Its schema, ids, reading and writing; the launch's `machineFile` option, the file's id used as
   the recovery id; `retrocore/machine/describe` and `change` on files; the host writing it as the machine changes;
   `session.json` naming the file; a project target's `machineFile`. Done when a machine file launches as its launch
   configuration did, off and running, keeping its journal under its id, and a project target launches one.

   **Built 2026-12-14.** [`MachineFile`](../../src/Retrocore.Hosting/MachineFile.cs) reads and writes the file:
   atomically, only when what it holds changed, keeping keys it does not know, and refusing to write a newer `format`.
   A new machine's id is a GUID; a given one, such as a launch configuration's or Retrocore Desktop's recovery id, is
   kept. Its `Launch` gives the launch options Start Machine gives a setup of it, from the catalog machine, its
   `options` and its [`MachineRun`](../../src/Retrocore.Hosting/MachineRun.cs), with its id as the `recoveryId` and its
   cards, settings and media as the `machineState`. `MachineFileTests` checks those, and that the runs and each
   machine's tape option are the extension's. [`MachineFileStart`](../../src/Retrocore.Hosting/MachineFileStart.cs)
   launches it for the debug host and the off machine: the launch's own options go over the file's; a `machine` or
   `recoveryId` that disagrees, and any `machineState`, are refused; and once the cards or media change the host reads
   the file again and writes them into it, keeping its words where they are the same, unless the launch shapes the
   machine other than the file does. The journal's `session.json` names the file, and a project target's
   `machineFile` is its launches', without the file's run. The extension passes `machineFile` through, with the
   workspace folder its variables need and the file's id as the recovery id, and keeps no saved machine for it.
   `MachineFileLaunchTests` and `tools/Test-OffMachine.mjs` check them ([Devices](../Devices.md)). Offering a
   machine file's journal after a crash, which the extension does by a configuration's name, is left to phase 3.
3. **VS Code moves over.** The Machines view in place of Favorites, with stars; New Machine..., Recent quick starts and
   Save as Machine..., which can link a launch configuration to the file it makes; keeping the settings in step; and
   offering a machine file's journal after a crash by its `session.json`'s `machineFile`. Nothing is moved from
   favorites or saved machines ([decided 2026-12-14](#decided-2026-12-14)). Done when a machine made in VS Code, as a
   new machine or a quick start, launches from the Machines view off and running, and a crashed machine file's journal
   is offered under its machine.

   **Started 2026-12-14.** The language server's side is built:
   [`MachineLibrary`](../../src/Retrocore.Hosting/MachineLibrary.cs) answers `retrocore/machines/list` (each data
   folder's `Machines`, the workspace's files the extension gives, and the recent quick starts, newest first, with
   their stars), `create` (a new machine in a folder of its own, numbered when its name is taken, or a quick start in
   local data's `Recent\<id>\`), `update` (its name, renaming its file and its own folder, description, setup, cards and
   media), `keep` (Save as Machine..., moving a quick start's folder into a data folder, its id kept), `used` and
   `star`. The last ten quick starts are kept, and besides them any whose journal keeps anything.
   [`SharedSettings`](../../src/Retrocore.Hosting/SharedSettings.cs) keeps the stars in `settings.json`, keeping the
   keys it does not write. `MachineLibraryTests` checks them.

   The extension's side is built too. The **Machines** view ([machineFiles.ts](../../extension/src/machineFiles.ts),
   the entry in [machineEntry.ts](../../extension/src/machineEntry.ts)) replaces Favorites and the
   `retrocore.favorites` setting: the starred machines, each data folder's, the workspace's and the recent quick
   starts, each loading off and starting. Start Machine makes each start a recent quick start and lists the starred
   and recent ones first; Start Last Machine starts the machine file started last, else the newest. New Machine..., Save as Machine... (a quick start kept,
   or a launch configuration's machine made a file, which its entry can then launch, its recovery id going with it
   only then), star, rename, describe and remove (to the trash) act on them, and the Machine view's star stars the
   machine shown. The off machine shows a machine file, and a setting changed off is written to it. A crashed machine
   file's journal is offered by its `session.json`'s `machineFile`, and a quick start's stop notice offers Save as
   Machine.... The editor tests' `machineFiles.ts` saves a setup as a machine, stars it, changes a setting off, starts,
   describes and renames it, keeps a quick start, makes a new machine and removes them, with the hosts' data folder
   and roaming settings kept apart from the user's; `machineMenu.ts` and `offMachine.ts` run Start Machine's quick
   starts. Crash recovery by `machineFile`, the stop notice and a launch configuration's Save as Machine... are not
   in them.

   The settings are kept in step too: [sharedSettings.ts](../../extension/src/sharedSettings.ts) keeps
   `retrocore.media.history.*` and `settings.json`'s `media.history` in step at the user level against a merge base,
   through the language server's `retrocore/settings/get` and `set`. `SharedSettingsTests` checks the file is written
   only when it differs and keeps what else it holds; the editor tests' `sharedSettings.ts` changes the size in VS
   Code and in the file, and sets a workspace value that stays out of the file. Both sides changed, and a change made
   while the extension was not running, are not in them.
4. **References and the machine's own media.** Library, relative and absolute references, finding by hash, `Disks\`,
   `Tapes\`, and the [`Unsaved\` mirror](#the-unsaved-mirror) of the recovery journal. This is [the media
   plan's](MediaPersistence.md#phases) sixth phase. Done when a machine's folder copied to a PC with no journal for it
   starts with its unsaved media, changed, and a machine in a git repository is never mirrored.

   **Built 2026-12-15.** The references are built: [`MediaReferences`](../../src/Retrocore.Hosting/MediaReferences.cs)
   finds a drive's image as its entry refers to it, in a library, relative or absolute, and says how the machine refers
   to an image it puts in a drive: as its own in its folder, in a library when it is a file in one, relative within its
   git repository, else by its full path. [`MediaLibrary`](../../src/Retrocore.Hosting/MediaLibrary.cs) finds the
   libraries (each data folder's `Software` and `locations.json`'s `libraries`), names each by its `library.retrocore`,
   else by its data folder or folder (by its full path at a drive's root), reports two of one name, and finds an image
   by its hash among the library's images with its extension whose bytes are on the PC, so a search does not download a
   library OneDrive keeps in the cloud. A launch or the off machine puts each image in where it is found, says one that
   cannot be found and leaves its drive as the launch gives it, and, when it writes the file, writes an image found by
   its hash into it; several with the hash are named with the launch's problems, and none is chosen. A save of a library
   image writes its new hash into the file, and Save as Machine... refers to a launch's images as the machine would.
   `MediaReferencesTests` checks them. `library.retrocore`'s hash was not updated then: its items came with [phase
   5](#phases), whose save keeps it. An image is found by its path first and by its hash only when the path is gone, as
   above, so two libraries one name stands for on two PCs give whatever image each has at the path: a data folder shared
   between PCs whose default data folders differ is `Software` on one and named for its folder on the other, unless its
   `library.retrocore` names it. The [`Unsaved\` mirror](#the-unsaved-mirror) is built:
   [`UnsavedMirror`](../../src/Retrocore.Hosting/UnsavedMirror.cs) copies a cleanly stopped journal as above when the
   language server is asked (`retrocore/machines/mirror`), after the off machine changes a machine, and after a recovery
   decision, and a launch makes the journal from the copy (`RecoveryJournal.Adopt`). A copy names the PC that wrote it
   (an id in local data), each file's SHA-256, and the copy it came from; another PC's copy is this PC's to replace only
   once a launch took it whole, as its hashes say, so no clock decides. A launch takes it in place of this PC's journal
   when that journal is still as the copy the new one came from, as when two PCs take turns; one this PC cannot take, as
   its journal keeps unsaved media the copy did not come from, is left and said. A machine whose folder holds another
   machine file is not mirrored, as the folder is not its own, nor are quick starts, in local data. `UnsavedMirrorTests`
   checks them. The extension asks for the copy as a machine file's session ends and shows why when it was left for a
   reason the person can act on, shows a recovery decision's `problem`, and starts Save As... in the machine's `Disks\`
   or `Tapes\` and a recording in its `Tapes\`, making the folder for the dialog and removing it after when it is still
   empty and the file chosen is not in it ([`machineMedia.ts`](../../extension/src/machineMedia.ts)); a recent quick
   start's Save As starts beside its image, as its folder is in local data. Retrocore Desktop asks for the copy after a
   clean stop with [phase 6](#phases).
5. **Libraries.** `library.retrocore`, the local index, metadata from images, read-only and locked libraries in the
   default lock, and inserting from a library. Done when a library of a few hundred images browses without reading them,
   inserting a disk finds it by title, and a locked library's disk loads locked.

   **Built 2026-12-15.** [`LibraryFile`](../../src/Retrocore.Hosting/LibraryFile.cs) reads and writes
   `library.retrocore` atomically: its `format`, `name`, `id`, `kind`, `loadLocked` and its items by path, keeping keys
   it does not know and refusing to write a newer `format`; `MediaLibrary` takes its name, id and `loadLocked` from it.
   [`ImageMetadata`](../../src/Retrocore.Hosting/ImageMetadata.cs) reads what an image says of itself, without writing
   it: a WOZ's `META` (title, subtitle, publisher, developer, the year from its copyright, side, the machines by the
   catalog's ids, and ids of the same form for the IIc, IIc Plus, IIgs and Apple III Plus it lacks, the memory, and
   WOZ-A-Day's `genre` as a tag) and, without one, its `INFO` hardware and memory; a 2MG's comment and creator; and a
   disk's file system and volume from its catalog, DOS 3.3 and 3.2 by the VTOC, ProDOS and SOS by the volume directory
   in either sector order, and Pascal, from sector images, a 2MG's blocks and a 5.25-inch WOZ's decoded tracks.
   [`LibraryIndex`](../../src/Retrocore.Hosting/LibraryIndex.cs) keeps each library's index in local data
   (`Libraries\`), each file's length, time, SHA-256 and metadata, and reads a file only when it is new or its length or
   time changed; one whose bytes are in the cloud only is listed and not read. `MediaLibrary.Browse` gives a library's
   images from it, with the user's items over the images' own metadata, an item following its image moved within the
   library by its hash. `LibraryTests` checks them, browsing a library of 300 images that is read once and then not at
   all, and WOZ-A-Day's Apple Pascal and Wizardry images' `META`.
   [`MediaLibraries`](../../src/Retrocore.Hosting/MediaLibraries.cs) says which library holds an image: one in a library
   `locations.json` marks read-only is a read-only image (`MediaActions.IsReadOnlyImage`), which loads locked, saves
   neither over itself nor as a new image in the library (`readOnly`, reason `library`, in the save's answer and the
   device list's `DeviceJson`), and takes no recording, even inside a writable library within it, when the library is
   not used because another has its name, or through a link that leads into it; one in a library whose
   `library.retrocore` says `"loadLocked": true` loads locked as its default lock (`MediaActions.Register`), which the
   machine can unlock. An image in libraries one inside another is in the innermost. A save of an image in a writable
   library keeps its new hash in the library's item for it, following an item to an image moved from its path by the
   hash it had, as browsing does, when the item's path names no file. The language server answers
   `retrocore/libraries/list` and `retrocore/libraries/images`, the images a drive takes and a catalog machine runs,
   each image once, in its innermost library. `DefaultLockTests` checks them. A drive's **Insert...** in VS Code offers
   the libraries' images that the drive takes and a catalog machine runs, by the language server's
   `retrocore/libraries/images`, in a quick pick found by title, tag or folder, with **Open File...** first for the open
   dialog; the pick shows at once, busy while the libraries are read, and the dialog opens in its place when no library
   has an image ([libraryImages.ts](../../extension/src/libraryImages.ts)).
6. **Retrocore Desktop.** Opening and writing machine files, the file association, its list of machines and recent
   quick starts, and the shared `media` settings, which give it a history setting of its own. This is its plan's
   [phase 3](Desktop.md#phase-3-machine-files-and-media) for machine files. Its machines and those it sets aside are
   recent quick starts rather than `settings.json`'s, with **Save as Machine...**; the old `desktop` keys are not read
   ([decided 2026-12-14](#decided-2026-12-14)). Done when a machine made in VS Code opens
   and runs in Retrocore Desktop with its unsaved media, and the reverse.

   **Built 2026-12-15.** The app shows a machine file: one it is given (`retrocore-desktop <file>`, as the file
   association opens one), else the one it showed last, else a new quick start of the Apple IIe; a `--machine` start,
   Start Machine and Switch Machine make a new recent quick start (`MachineLibrary.Create` with `recent`) from the
   launch configuration (`DesktopSetup`). It sets each up through `MachineFileStart`, as the debug host's launch does,
   so another PC's copy in `Unsaved\` is taken in, and the host holds the file's recovery journal under the file's id.
   Local data's `desktop.json` names the file shown and those set aside: a machine left while its journal keeps
   anything is set aside, offered as the app starts and shown again by its file. A setting changed while off is written
   into the file's `options` first, then the machine is rebuilt; cards and media are written into its `state` with
   `MachineFileStart.Keep`, as the machine stops, changes and the app closes. After a clean stop, a recovery decision,
   a discard, a switch and closing, the app copies the machine's journal into `Unsaved\` (`UnsavedMirror.TryMirror`) on
   a background chain, which closing waits for. The pane's **Machines** section lists the starred machines, each data
   folder's and the recent quick starts, as the extension's Machines view does, with **Star**, **Show This Machine**,
   **Open Machine File...** and **Save as Machine...**, which moves a quick start, shown and off or set aside, into the
   default data folder (`MachineLibrary.Keep`). The published app associates `.retrocore` (Windows reads a machine
   file's extension from its last dot) with itself for the user on Windows (`HKEY_CURRENT_USER\Software\Classes`, the
   default only when nothing else is), each time it starts; a `.retrocore` that is not a machine file is said and not
   opened. Save As and a tape's Record start in the machine's `Disks\` or `Tapes\`, as the extension's do. Its Settings
   view has **History** and **History size**, written to `media.history` in `settings.json`, which it reads as it
   starts. The old `desktop` keys are not read, and are dropped the next time the app writes its settings.

   `DesktopMachineFileTests` checks a machine made in VS Code (the language server's create, a debug session changing
   its disk) opening in the app with its disk changed and kept, a clean stop mirroring it, the app's quick start
   launching in the debug host with its disk changed, a copied folder starting on a PC with no journal, settings and
   media written into the file, Save as Machine... of a quick start shown and of one set aside and refused for one
   another process has, a running machine kept as another is shown, a library file not opened, stars, and a path given
   with other separators; `DesktopRecoveryTests` the journal across switches and crashes;
   `DesktopFileAssociationTests` the association, in a test key of its own. Run by hand on 2026-12-15 on Windows with
   the Debug build and its own settings, local data and data folder: a machine made through the language server and
   changed by a debug session (a WOZ's protection, as a `.dsk` keeps none) opened from the command line, ran with its
   disk `changed · kept from the last run`, was listed under its data folder, starred (`machines.starred` written,
   **Starred** listed), stopped (its `Unsaved\` written), and set aside when a `--machine` quick start was shown; that
   quick start's disk, changed in the app, launched in the debug host changed. The run read the window through UI
   Automation, as the session had no screen to capture: Save as Machine... and Open Machine File... were not opened
   there (the section's **More Actions...** offers UI Automation no Invoke), the association was not registered (the
   Debug build leaves it to the published app), and the History settings were not changed there.

   **Changed 2026-12-16.** The pane's Machines section is now the Desktop's **Machine Library** view, which opens
   first, with Recent, Starred and Saved and a dot on machines not saved yet; nothing starts unless `--start` is given
   ([Desktop](Desktop.md#the-window)).
7. **ROM libraries.** Finding dumps by hash before `RETROCORE_CACHE`. Done when a machine whose dumps are only in a
   ROM library, under other names, starts with them, and a launch's explicit paths still win.

## Decided 2026-12-11

The review of 2026-12-10 raised five questions, which the user decided on 2026-12-11:

1. **The cache keeps its default**, `%USERPROFILE%\Retrocore`, rather than moving to `%LOCALAPPDATA%\Retrocore\Cache`
   as agreed on 2026-11-14.
2. **AppleSharp is to be retired**, rather than moved onto machine files or kept: Retrocore Desktop runs the Apple IIe
   and every other machine, and is the standalone host machine files are for. Its Disk II write-back and its slot 7
   write-through go with it. (Done 2026-12-13: AppleSharp, its tests and its acceptance script were removed.)
3. **A disk's own choice of history stays with its history** in local data, as built, so it follows the image; the
   machine file has no `history`.
4. **`Retrocore.Hosting` comes first**: Retrocore Desktop's library split is made before phase 1, which puts the places
   in it, rather than in `Retrocore.Debug`.
5. **Retrocore Desktop's machines become recent quick starts**, as other unsaved starts do, with **Save as Machine...**
   offered for the one it was showing, rather than machine files in the default data folder, which would be backed up
   at once but would fill it with machines the user never chose to keep. (Since
   [2026-12-14](#decided-2026-12-14) nothing is carried over from its old settings, and Save as Machine... is there for
   any recent quick start.)

## Decided 2026-12-14

Building phase 2 raised one question, and starting phase 3 four more, which the user decided on 2026-12-14:

1. **The hosts keep their own copy of the catalog**, checked against the extension's, to turn a machine file's catalog
   machine and run into launch options. `Retrocore.Hosting`'s `CatalogMachine` already held each catalog machine's
   launch options for projects, with a test that compares them with `machines.ts`; it gained the tape option, and
   `MachineRun` makes the runs as `startFlow.ts` does. The other choices were a JSON file of the catalog that the
   extension and the hosts both read, which would change the extension's build and packaging and still leave the
   runs written twice, and machine files that keep their launch options, which would tie the file's format to the
   debug host's launch arguments and say one thing twice in it. Retrocore Desktop's own `MachineCatalog` stays until
   [phase 6](#phases) moves it onto machine files.

2. **Nothing is moved.** Retrocore has not been released, so the plan carries over no favorites, saved machines,
   recovery ids or Retrocore Desktop machines; [Moving to it](#moving-to-it) was the migration this replaces, and its
   tests go with it.
3. **A star is kept in the roaming settings**, as a list of machine ids (`machines.starred` in `settings.json`), rather
   than in the machine file, where starring would change a file a repository holds and every copy would share it, or
   not at all, which would leave a long list no way to bring the few used to the top.
4. **A launch configuration without `machineFile` keeps its saved machine** in workspace state, as now, rather than
   each one making a machine file in local data on its first launch, which would make a file for every debug launch
   and lose its link when the configuration is renamed. **Save as Machine...** makes one a machine file when wanted.
5. **The Machines view lists every machine file in the workspace**, found with VS Code's file search, rather than only
   those in a workspace folder's `Machines\`, so a project target's machine file anywhere in the repository is listed.

## Decisions (agreed 2026-11-14)

- **Machines are files Retrocore owns**, `.machine.retrocore`, which VS Code and the standalone emulator share; VS
  Code's saved machines and favorites become them. (Since [2026-12-14](#decided-2026-12-14) existing ones are not
  moved: the Machines view replaces favorites, and a launch configuration keeps its saved machine.)
- **The default data folder is `Documents\Retrocore`**, which OneDrive's folder backup covers; more can be added.
- **One folder per machine**, with its machine file and its `Disks`, `Tapes`, `Unsaved` and `Snapshots` inside.
- **The history stays in local data**, never in a data folder, so syncing does not churn.
- **Roaming settings hold preferences; local `locations.json` holds paths.**
- **Quick starts stay in local data**, the last 10 under **Recent**, until **Save as Machine...** makes them machine
  files; the stop notification offers it when one stopped with changed disks.
- **VS Code's settings and the shared `settings.json` are kept in step both ways** at the user level; workspace values
  stay VS Code's own.
- **A data folder's library is `Software\`**, beside `Machines\` and `ROMs\`.

After the reviews:
- **The machine file only describes the machine**, with a stable id; running it never writes it. Unsaved changes are in
  the recovery journal in local data, mirrored into `Unsaved\` after a clean stop, except inside a git repository.
- **A machine in use is recorded in local data**, with its process id, not as a file beside the machine.
- **A launch names a machine file with `machineFile`**; `machine` keeps its meaning.
- **Migration names machines by configuration and workspace**, keeps variables and scopes, and can be undone.
  (Dropped on [2026-12-14](#decided-2026-12-14): nothing is moved.)
- **Settings are merged against a stored base**, and the clock writes at the scope its value comes from.
- **Read-only libraries load locked, and a library can load its disks locked.**

### Revised 2026-12-10

The decisions above stand, but where the code built since has overtaken them:
- **Phase 1 was proposed in `Retrocore.Debug`**, which the debug host, the language server and Retrocore Desktop
  share, rather than a new library; a choice, not a change the code made. On 2026-12-11 `Retrocore.Hosting` was made
  to come first instead ([decided](#decided-2026-12-11)).
- **The standalone emulator is Retrocore Desktop**, not AppleSharp, which
  [its plan](Desktop.md#decisions-agreed-2026-11-14) kept as the minimal SDL emulator; on 2026-12-11 it was decided
  to retire AppleSharp instead ([decided](#decided-2026-12-11)).
- **A machine's id is its recovery id.** The journal was built keyed by a launch's `recoveryId` and Retrocore
  Desktop's `desktop.recoveryId`, and a built disk's history by that id; a machine keeps the id it had, so nothing kept
  is lost.
- **The history is keyed by the disk, not the machine**: as built, a disk's history follows its image's path, which
  the plan had said was the machine id's.
- **The places on macOS and Linux are where .NET puts them**, as the code already does: on macOS the settings and local
  data share `Application Support/Retrocore/` (there is no roaming profile there to keep apart from), and on Linux the
  folders are `Retrocore`, not `retrocore`. The plan had `Local/` on macOS and lower case on Linux, which would have
  moved data the hosts already keep.
- **The machine file's media are `MachineConfiguration.Capture`'s**: `lock` only where it differs from the
  source-aware default lock, and the hardware's `settings`, in place of `locked` on every drive.
- **`Unsaved\` holds the journal's snapshots as they are**, some in Retrocore's own formats, as the media plan's
  snapshots already were.
