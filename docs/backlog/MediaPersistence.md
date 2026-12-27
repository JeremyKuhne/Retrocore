# Backlog: saving media back to images

How disks, tapes and other media the machines change get back to image files, and how unsaved work is recovered.

**Status:** proposed 2026-11-14 and revised the same day after two reviews. Phase 1 is built for the Disk II
([phases](#phases)); phase 2, every drive saving, is built: the Apple II's block drives and the TRS-80's and Color
Computer's floppies save. Phase 3, the UI, is built: the Drives view's rows, Save in each state, Revert and Discard with
Undo, the eject prompt, and the disks the machine ejects. Phase 4, the recovery journal, and phase 5, the history, are
built. Phase 6, with machine files, is built (2026-12-15), and phase 7 in part: blank tapes to record on, and the Lisa's
blank floppies and ProFiles (2026-12-16, #714), but not yet the ProDOS 800K disk its "done when" names. The
[decisions](#decisions-agreed-2026-11-14) were agreed with the review's findings in mind, and [simplified on
2026-12-16](#simplified-2026-12-16); of that simplification the settings (item 5) and the mirror's removal (item 2;
step 1 of the simplification order) and the history's guards (item 3; step 2) are built, and item 4 held already. Where machines and their unsaved disks are kept is [machine files, data folders and
libraries](MachineFiles.md).

The [local persistence contract](#local-persistence-contract), adopted 2026-12-17, supersedes the earlier
no-loss goal. The old decisions and completed phases below record how the current implementation got here.

It takes over the second step of [the media library's order of work](Media.md#order-of-work) ("media slots, with
dirty tracking and save on eject; then the Model I's disk write-back"), and follows its layers: formats in
`Retrocore.Media`, the machines' drives above them, the hosts above both.

## Local persistence contract

Retrocore is a single-user desktop app. With working local storage and checkpoints completing on schedule, a host
crash loses at most one checkpoint interval (30 seconds by default). If a checkpoint fails or falls behind, report
it. A save never corrupts the image: write and flush a temporary file before atomically replacing the original.
Notice outside edits and check file length and SHA-256 before replacing an image. This is not a guarantee against
an external writer racing the replacement.

One process at a time writes a machine's journal, under `journal.lock`. The language server remains a writer for
off-machine actions; the debug host and Desktop also write local data. Keep the per-image lock to serialize
Retrocore saves to the same image and output replacements through publication or rollback. A Record request refuses
an already-held lock; it is not held for the life of a printer or serial attachment. Keep one backup per image save,
the sharing-violation retry for image saves, and a simple lock on the shared history store. Pending history writes
and retries reserve association order in their own process only; completed and abandoned work releases those reservations.
Check one mount generation at the operation that uses a confirmation, not repeated checks after
awaits or in queues. This contract does not cover cross-PC adoption, arbitrary multi-writer interleavings on the
same local data, hostile local storage, or mismatched extension and host versions. Media codecs still validate
untrusted images.

### Simplification order

Use this contract for new work now. [The broad hardening PR](https://github.com/JeremyKuhne/Retrocore/pull/717) was
closed unmerged. Before removing features, run the existing local crash-recovery,
failed-write, and outside-edit tests to establish what is already covered. Recovery after a checkpoint does not
prove the 30-second bound: measure the age of the last recoverable changes while a guest keeps writing, including
the delay when a drive is busy, and record any gap before changing the scheduler.

Baseline on `66f5ba0a`: the focused Release run passed 45 tests (one link test skipped), including the
block-controller journal reopen, failed-checkpoint reporting, and outside-edit detection and save conflict.
The reopen test commits explicitly and closes without a final save; it does not kill a host or measure
checkpoint age. The baseline scheduler could defer a busy drive for up to five seconds after a tick. The overdue
indicator currently uses two intervals, so it is not evidence that the one-interval target is met.
Two Release debug-host runs with a continuously writing Apple II block image saw their first commit at
33.60 and 33.72 seconds after configuration. Subsequent commits were about 30 seconds apart. In the
second run, all three commits were marked mid-write. After killing the host, a fresh host recovered
block 5: all 512 bytes matched the latest committed snapshot, and the original image stayed unchanged.
This confirms recovery from the last commit in this scenario, but the first commit missed the target
in both runs.

The timer remains at 30 seconds by default. A tick now requests capture without waiting for a writing drive to
become idle, and the snapshot is marked `midWrite`. If a tick joins a non-periodic checkpoint already waiting,
its next look captures the drive without waiting for the five-second timeout. The target is to start capture,
not to guarantee when the OS schedules the host, a lock becomes available, or journal I/O finishes.

Repeating the Apple II workload with the revised Release host, at the default interval, observed commits at
28.72, 58.73 and 88.71 seconds after configuration. All were marked `midWrite`. After killing the host, a fresh
process read all 512 bytes of block 5, matching the latest committed snapshot; the source image stayed unchanged.
The first and last snapshots had the same bytes, so this readback distinguished the last commit from the second,
but not the first.

Measured again on 2026-12-18 with `tools/Measure-CheckpointAge.mjs`, at the default interval on the Release host
on Linux, with workloads whose every commit holds different bytes, times counted from just before launch. A Color
Computer's Disk BASIC rewrote a file with a counter in a loop at the machine's own speed, from `RUN` typed at 3.32
seconds; commits came at 30.73, 60.72 and 90.71 seconds (counters 34, 89 and 141). A Model I recorded an 8 KB program
with CSAVE at its own speed, typed at 98.02 seconds; commits came at 120.71, 150.70 and 180.69 seconds, all `midWrite`
(646, 2,498 and 4,351 bytes of CAS). No commit came more than 30.00 seconds after the one before it, or after the
guest started writing. Each host was then ended with SIGKILL, 12.63 and 17.32 seconds after its last commit, and the
language server, a fresh process, saved the kept medium: the floppy image held counter 141, the latest commit's and
no earlier one's, and the CAS file matched the latest snapshot byte for byte. The Apple II runs above cover block
devices; a Disk II run needs a DOS disk the test environment did not have.

The removals below were waiting for the [Coleco ROM sources](../ColecoAdam.md#roms), which landed on
2026-12-18.

1. Remove the `Unsaved\` mirror, cross-PC adoption, and `media.mirrorUnsaved`. Unsaved work then stays in the
   local journal; save the image to put changes where a backup or another PC can see them. Done 2026-12-19.
2. Keep the chunked history store, but remove its symlink, clock-skew, and damage-repair guards. Report unreadable
   versions. Judge whether capped copies can replace the chunk store only after simplifying it, including for
   large images such as 32 MB ProFiles. Guards removed 2026-12-19; replacing the store is still to be judged.
3. Simplify confirmation in Desktop and VS Code together; keep the mount generation and save hash, and remove
   the older-client capability flag and refusal path. The flag and refusal path removed 2026-12-19, and the TRS-80
   media commands now go through the Drives view's. Insert and New Blank Image in both front ends check the machine
   and mount once, as they act, rather than after every dialog; the host refuses a stale mount by its generation.
4. Rename an unreadable journal once and report it. Resolve only the final image symlink on save; watch only the
   image's folder. Simplify library path handling and remove the PET tape-skip verification machinery. Keep library
   indexing's cloud-only and junction exclusions. Done for saves 2026-12-19: a save follows the image's own link only
   (an output's one-file check still follows folder links). The PET tape skip's ROM hashes and its mount and dirty
   rechecks were removed 2026-12-19; it still checks that the tape is canonical, which is what keeps its result the
   ROM's. An unreadable journal is now moved aside without a resumable pending folder (2026-12-19). Only the image's
   folder is watched (2026-12-19); a sweep notices a change to a linked image's target. A read-only library's check
   follows only a file's own link, as a save does (2026-12-19).

Remove obsolete tests with their code. Update the device and machine-file documentation when the corresponding
behavior changes, not while the features are still in use.

Carry forward only the held PR changes that address local user failures:

- A periodic checkpoint captures a busy drive at the 30-second tick as `midWrite`; a failed checkpoint keeps a
  tick that arrived during the attempt. The host still cannot guarantee when the OS finishes journal I/O.
- A failed history write does not mark its snapshot kept. The next checkpoint retries it; Desktop and the debug
  console report failure and recovery. `MediaHistoryTests.AFailedHistoryWriteIsTriedAtTheNextCheckpoint`
  verifies a transient failure and the same snapshot written once without a guest write.
- Printer and serial `record` keeps the old output attached if opening the replacement fails. It refuses to
  truncate its currently attached path, and reports a pending write failure before touching the destination.
  `OutputDeviceTests` covers both output kinds and switching paths.

Recording to a selected tape path honors the destination without inferring consent from the picker or a hash read
after it. An occupied path goes through a recording-specific Replace prompt before a changed tape is detached; only the
accepted revision may be replaced, and the write rechecks it under the image lock. An unapproved file that appears
before the write is refused. This focused change is complete in `TapeMedia`, the shared `MediaActions.Device` flow
and each direct target caller; `TapeMediaTests` covers refusal with the tape and Undo intact, explicit replacement,
an absent path, and a file appearing before the write. VS Code and Desktop ask about starting the new recording,
not saving the currently mounted tape. A blank image still requires a new path even if a revision was supplied.
The combined Release selectors for recovery, output, saves, history, Desktop recovery and startup, tape and Model 100
passed 185 tests on the branch reconciled onto `d5ea0ec4`; one symlink-watcher test was skipped. The recovery DAP test
and 26 VS Code drive and history tests passed there. A fresh Model I DAP run rejected both the unapproved destination
and an outdated hash, then started recording and backed up the exact bytes that were accepted. Before reconciliation,
the VS Code development host showed Replace and Cancel, not Save As, when recording to an existing CAS file. Cancel
left the cassette drive empty and all 72 bytes of the test file unchanged. The Desktop run reached the Windows picker
but ended before exercising its recording prompt. Do not bring over additional multi-writer, hostile-storage,
or older-client safeguards.

## What there is

| Machine | Device | Formats | Changes held as | Saves |
| --- | --- | --- | --- | --- |
| Apple II, Apple III | Disk II drives (`Apple2FloppyDrive`) | `.woz`; `.dsk`, `.do`, `.po`, `.d13` converted to WOZ (every `.dsk` as DOS order) | `WozDisk` bit tracks, with `IsDirty` and `Version`; `IsReadOnly` is a plain property, so a lock change is not counted | `save` to `.woz`, or `.dsk`/`.do`/`.po` decoded back to sectors; atomic, through a temporary file; asks first in the Drives view |
| Apple II | 3.5 drives (`Apple2Disk35Drive`) | `.po`, `.2mg`, `.hdv`, `.img`, 3.5-inch `.dsk` | `Disk35Disk` blocks, with `IsDirty` and `Version`; the 2MG header is dropped on load | no |
| Apple II, Apple III | ProFile (`ProFileDrive`) | `.po`, `.hdv` | a writable `MemoryBlockDevice`, a `_changed` flag | no |
| Lisa | Sony 400K drive (`LisaSonyDrive`) | DiskCopy 4.2, inserted by code | written tracks' bits, read back into the `DiskCopyImage`'s sectors after each write, with `IsDirty`; `ToImage` writes the image | no |
| Lisa | ProFile (`ProFileDrive` on `LisaProFilePort`) | raw 532-byte blocks (`.image`, as IDEFile, ESProFile and Cameo/Aphid keep them) and LisaEm's DiskCopy 4.2 images, read and written by `ProFileImage`; inserted by code | a `TaggedBlockDevice`, each block's 20 tags with its data, with `IsDirty`; `ProFileImage.ToRawImage` and `ToDiskCopyImage` write the image | no |
| Apple II | Slot 7 block storage (`Apple2BlockStorage`, now the Retrocore Block Controller) | `.po` | a `MemoryBlockDevice` that is read-only (its default), a `BlockWritten` flag; the ROM's write capability is set once, when the machine is built | no; its media is fixed (before phase 4) |
| Model I, III, 4, II | Floppy drives (`FloppyDrive`) | JV1 (`.dsk`), JV3, DMK, IMD | `FloppySector` data changed in place by the controller; a per-drive `Changed` | no; JV1 and JV3 writers exist, DMK and IMD have none (before phase 2) |
| Model I, III, 4 | Cassette (`Trs80CassetteDrive`) | `.cas` | `CassetteImage` bytes, and bits buffered in the recorder until it stops | a recording is written on eject, after the tape is detached, with `File.WriteAllBytes`; stopping the session first loses it (before phase 4) |
| CoCo | Cassette | `.cas`, and `.wav` recordings played as sound | `CassetteImage`, or a read-only `WaveTape` | as the TRS-80's |
| CoCo | Floppy drives (`FloppyDrive` on `CocoDiskController`) | JVC only (`.dsk`, `.jvc`) | `FloppyDisk` | no; `JvcFormat.Write` writes only 18 sectors of 256 bytes (before phase 2) |
| CoCo | ROM pack (`cartridge`) | ROM image | ROM; not a device | never: read-only |
| Apple-1 | Cassette (`Apple1CassetteDrive`) | `.wav` | `Apple1Tape` half-cycle lengths | a recording is written on eject, as `ToWave()` at 44.1 kHz, which is not cycle-exact (before phase 4) |
| Altair | Cassette (`AltairCassette`, the 88-ACR on an 88-SIO) | `.tap`, the bytes in order | the tape's bytes, grown as the 88-ACR records, and a `_changed` flag | a recording is written on eject, and when the session ends or relaunches, with `File.WriteAllBytes` (before phase 4) |
| Altair | 8-inch floppy drives | SIMH `.dsk`, on the 88-DCDD ([Altair8800.md](../Altair8800.md)), built since | | |

What the hosts and views already do:

- `MediaState` has `Label`, `Format`, `WriteProtected` and `Changed` ("written since inserted"). The Disk II's
  `Saved(...)` resets it.
- `MachineConfiguration.Capture` keeps each drive's `path` and `writeProtected`, and leaves out media that cannot
  be inserted again: a disk a `dos` launch built, a tape being recorded (until phase 4, when a recording's file is
  written blank as it starts). A launch restores the saved machine and
  then, for a `dos` source or program, builds a fresh disk in drive 1 over it.
- Media leaves a drive by several paths: `eject`, an `insert` over a disk (which ejects first), removing a card, the
  legacy `retro/media` request, a 3.5-inch drive's own eject (which drops the disk before setting its flag), and the
  session ending. None of them asks about changes.
- A failed request answers `success: false` and the exception's message, which the extension shows as text.
- Write protection differs by drive: a Disk II disk loads protected, a 3.5-inch disk writable unless a 2MG locks
  it, a ProFile writable, slot 7 read-only.

## The model

### A medium

The media layer, `Retrocore.Media`, gets one interface for a mutable medium, which `WozDisk`, `Disk35Disk`,
`FloppyDisk`, `MemoryBlockDevice`, `CassetteImage`, `Apple1Tape` and the Altair's tape implement:

```csharp
public interface IMedium
{
    long Version { get; }                    // changes on every write, and on a lock change
    bool IsWriteProtected { get; set; }      // the lock; setting it changes Version
    MediumSnapshot Snapshot();               // an immutable copy, cheap: only chunks changed since the last one
}
```

- **Every mutation counts.** `FloppySector` stops handing out its data to change in place; the controller writes
  through `FloppyDisk`, which counts the write. `WozDisk.WriteBit` marks its track changed without allocating. A
  lock change is a change, so a lock-only edit can be saved.
- **Formats are codecs** beside the media, in `Retrocore.Media`: each reads an image and writes a snapshot, and says
  exactly what it could not hold ([below](#what-each-format-keeps)). The machines know none of them.
- **A drive** implements `IMediumSlot` (in `Retrocore.Media`): its `IMedium?`, and a **mount generation** that
  changes each time a medium goes in or out. The machines' assemblies, which reference both `Retrocore.Core` and
  `Retrocore.Media`, implement it; `Retrocore.Core` stays free of media and files, and `MediaState` only gains the
  version and generation to show.

### Its identity and source

The host gives each mounted medium a **medium id**, a GUID kept across sessions in the recovery journal and the
machine's state, so two `work.woz` images, or two disks a program ejected from one drive, are never confused. Its
**source** is one of:
- an **image**: its library reference or path, format, and **baseline**, the revision of the file it matches: length,
  last write time and SHA-256;
- **built**: made by the launch, such as a `dos` disk;
- **blank**: made by `new`;
- **recovered**: taken from the journal after a stop or crash, with the source it belongs to.

### Changed, stale and saved

- **Changed**: the medium's version differs from its **saved version**, the version of the last snapshot that was
  saved to its source without loss, or loaded from it. A built medium starts unchanged: it needs no first save, and
  only counts as changed once the machine writes it. A blank medium starts changed.
- **Stale**: the file no longer matches the baseline. Each host watches the images it has open, and checks again
  just before any write.
- **A save** commits a snapshot. If the format held all of it, the baseline becomes the file just written and the
  saved version the snapshot's. A **lossy** save, which the user allowed, writes the file and moves the baseline to
  it, but leaves the medium changed against it, and its full copy stays in the journal: reloading the image could
  not give the disk back, so nothing marks it clean.
- **Revert to Image** reads the file as it is now and replaces the medium with it, so it means the same whether or
  not the file is stale.

### One way out of a drive

Every way a medium leaves a drive goes through one host step, **prepare to detach**: an explicit eject, an insert
over it, removing its card, the legacy `retro/media` request, a relaunch, an off-machine change, a revert, and the
machine's own eject. For one a person started:
1. A new image is read and checked first, so a bad file leaves the old disk where it was.
2. An unchanged medium detaches.
3. A changed one answers `changed`, and the client asks: save, save as, discard (with Undo) or cancel. After a save
   the step checks again that nothing changed meanwhile.

For the machine's own eject, nothing can ask: the drive snapshots the medium into the journal, synchronously, before
it lets go, and the host keeps each ejected medium as its own entry, however many there are.

## What each format keeps

Three guarantees, which every format states for itself:
- **byte-exact**: an unchanged medium saved to its own format gives back the file's bytes; an unchanged save writes
  the file it read, not a re-encoding;
- **guest-equivalent**: the machine reads back the same data, though the file's layout may differ;
- **physical**: every bit, ID, mark, error and track the medium holds survives.

A save never converts silently. Each codec checks that it can hold the snapshot (track count, quarter tracks, sector
IDs, sides, density, sizes, marks, CRC errors, header fields), and anything it cannot is listed; the user can save
as a format that holds it, save anyway, or cancel.

| Format | Holds | What it can lose, and what changes here |
| --- | --- | --- |
| **WOZ** | physical: tracks, lengths, the quarter-track map, unknown chunks, and the write-protect flag, now kept in step with the lock | a WOZ1 image is written as WOZ2, and the save says so |
| **`.dsk`, `.do`, `.po` (5.25)** | guest-equivalent while every track is standard | the reader grows to 35-40 tracks, as the converter reads; a quarter track, a track that no longer decodes as 16 sectors, and a DOS volume other than 254 are reported. On load, a `.dsk`'s order is found from its filesystem, not assumed, and saved back the same |
| **`.d13`** | reads only | no writer from WOZ yet: save as `.woz` |
| **ATR** | guest-equivalent: the sectors, and the lock in bit 0 of the header's flags | the header's other bytes, such as APE's CRC, are not kept; a double-density image whose boot sectors were padded to 256 bytes is written with them at 128 |
| **2MG** | physical, once the header is kept: creator, version, comment, creator data, flags and unknown bytes | today `Disk35Disk` drops the header; it keeps it and rewraps on export. Its locked flag is the lock |
| **`.po`, `.hdv`, `.img`, 3.5 `.dsk`** | physical: raw blocks | nothing |
| **JV1** | guest-equivalent for one side, single density, sectors 0-9 of 256 bytes on every track, `$FA` marks on track 17 and `$FB` elsewhere, no CRC errors, IDs matching the track | the writer lists each of these it finds otherwise, and does not keep a track's sector order |
| **JV3** | physical for what `FloppyDisk` holds, but for a sector whose ID names another track or side than where it lies, which an entry cannot say, and double-density marks other than `$FB` and `$F8` | the writer puts each sector where it lies and lists those, and sectors past two tables; it packs the tables, so a changed save is guest-equivalent, not byte-exact |
| **JVC** | guest-equivalent for uniform geometry | the writer keeps the header it was read with, its sides grown to the disk's (none stays none unless the image would read as other sides), takes a new disk's geometry from its first track, and lists what does not fit it, single density and marks other than `$FB` |
| **DMK** | physical, with gaps and CRCs | the floppies' snapshot, and their recovery format ([below](#the-recovery-journal)); the writer lays out IBM gaps, or none for a track too full for them, except that a disk read from DMK keeps its image's layout (`DmkFormat.Layout`): each sector is written where it was, and a track whose sectors differ from the layout's is laid out again (a track formatted again with the same sectors in the same order keeps its gaps and any ID fields with no data). The CoCo loads it |
| **IMD** | physical for a track of one density and sector size; marks `$FB` and deleted | the writer keeps the comment, modes, maps, compression and sectors with no data of the image it was read from (`ImdFormat.Layout`), and lists a sector of another density or size than its track's first and `$F9` and `$FA` marks, which it writes as deleted |
| **CAS** | the decoded bytes the machine wrote | timing and the analog signal. Generating a waveform from a CAS needs the machine and baud rate: the supported ones are the Model I's 500, the Model III's 500 and 1500, Level I's 250, and the CoCo's 1500 |
| **TAP** | exact: the Altair's tape is the bytes in order, as the 88-ACR sends and receives them | none; its writer is today's eject |
| **WAV** | the Apple-1's tape format | written at 44.1 kHz, a recording is guest-equivalent, not cycle-exact; the recovery journal keeps the half-cycles themselves |

## Write protection

Two things are kept apart:

- **The lock** says whether the machine can write the disk, as a real disk's write-protect tab does. It belongs to
  the medium: WOZ, 2MG, JV3, DMK and ATR store it, saving writes it back, and changing it is a change to save.
  Formats without one forget it, though the machine's state keeps it.
- **A read-only image** is one the host cannot write: a read-only file or folder, an image under
  `RETROCORE_CACHE`, or one in a read-only library ([machine files](MachineFiles.md#libraries)). It saves only with
  save as.

**The default lock depends on the source.** A read-only image loads locked, and so does any disk from a library set
to load its disks locked, as one of master disks would be. Any other disk loads with the lock its image stores, and
otherwise unlocked. Unlocking a read-only image is allowed: the machine writes its copy, which saves as a new file.
Since 2026-12-26 a read-only image in an [archive](../Devices.md#archives) loads unlocked, as it saves to the machine's
own copy.
The machine's state keeps each drive's choice, and it wins over the default. This replaced the per-drive defaults,
including the Disk II's loading every disk locked ([phase 4](#phases)).

**Hard disks**, which have no tab:
- A locked **ProFile** fails writes as the drive does when a write fails: the operation-failed bit in its status. That
  is `$27`, an I/O error, through the Apple II's ProFile ROM, and an I/O error through the Apple III's SOS driver;
  neither can report write protection, and the docs say so.
- **Slot 7** gets a writable block device, whose disk goes in and out while the machine runs. A write to a locked disk
  answers `$2B`, write protected, at once, and its ROM's capability byte follows the lock at once: ProDOS reads that
  byte only to install the driver as it starts and does not use its write bit, so no lock waits for a power-on
  ([phase 4](#phases)).

## Saving

### A save, step by step

1. **Snapshot.** At one point under the session's lock, the host takes the medium's snapshot with its medium id,
   mount generation, version, lock, format and baseline. The snapshot is immutable; nothing else happens under the
   lock, so the guest does not wait on the disk.
2. **Encode.** The codec writes the image and its list of losses, off the machine's thread.
3. **Commit**, per destination one at a time: Retrocore's hosts on one PC share a lock per image file in local data.
   The host reads the file's revision again; if it is not the baseline the user authorized, the save stops with
   `conflict`. Otherwise it keeps the revision it just read as the backup and replaces the file.
4. **Complete**, only if the drive still holds the same mount: the baseline and saved version move as
   [above](#changed-stale-and-saved). A save that finishes after its disk was ejected marks nothing. The current
   implementation checks both the mounted object and generation; the simplified target uses the generation alone.

### Writing the file

- **Atomic where the file system allows.** The host writes `.name.<guid>.saving` beside the image, flushes it, and
  replaces the image: `File.Replace` on Windows, which keeps the file's attributes and ACLs and gives the backup, and
  a rename elsewhere. A failed write leaves the image as it was and removes the temporary file.
- **Links.** A symbolic link is followed and its target replaced, so a link into a repository stays a link.
- **Transient locks.** OneDrive and antivirus programs hold new files briefly. A sharing violation is retried for
  about two seconds before it is reported, and is never shown as a read-only file, which is told by the file's
  attribute or a denied ACL.
- **What is promised.** The check and the replace are as close together as the file system lets them be, and other
  Retrocore hosts take the same lock; a program outside Retrocore that writes the file in that instant can still be
  overwritten, and the backup then holds what Retrocore read. On a network share or a synced folder the replace is
  atomic only for that file, not across files. Save as creates a new file and never replaces one without the
  dialog's question.
- **One backup, always.** Replacing an image keeps the revision it replaced as one backup in local data, whether or
  not history is enabled. Saving never claims a backup it did not make.

### When media is written

| When | What happens |
| --- | --- |
| **Save** | The medium is written to its source, in its format, keeping a backup. It asks only when something is off ([below](#saving-in-each-state)). |
| **Save as** | Written to a path and format the user picks; the medium then comes from it, with a fresh history. |
| **Eject**, by the user, and every other detach | [Prepare to detach](#one-way-out-of-a-drive): save, save as, discard (with Undo) or cancel. |
| **Eject**, by the machine | Snapshotted into the journal before it lets go, and kept under its drive. |
| **A recording** | A changed tape like any changed disk: written to its file on Save, through the same writer, asked about on eject, and kept in the journal at stop or a crash. A file that appeared at its path since the recording started is a conflict. |
| **Session end** | Nothing is written to images. The journal's last snapshots are the machine's unsaved state ([below](#the-recovery-journal)). |
| **Checkpoints** | Every 30 seconds while a medium changes, a snapshot goes to the journal, and to the history when it is on. Never to images. |
| **Write-through** | Later, and separately ([below](#write-through)). |

| Device | Save | Save as |
| --- | --- | --- |
| Disk II | `.woz`, `.dsk`, `.do`, `.po` | the same; `.d13` needs a writer first |
| 3.5 drive | its own format, 2MG rewrapped | `.po`, `.2mg`, `.hdv`, `.img` |
| ProFile, slot 7 | `.po`, `.hdv` | the same, and `.2mg` |
| TRS-80 floppies | JV1 when the disk fits, JV3, DMK, IMD; Teledisk and flux captures are read only, and save as another | DMK always; JV3, IMD and JV1 when the disk fits (the Model II: DMK, IMD and JV3) |
| CoCo floppies | JVC when the disk fits, DMK | DMK always; JVC when the disk fits |
| Cassettes | the recording | `.cas` (TRS-80, CoCo), `.tap` (Altair) or `.wav` (Apple-1, the CoCo's tapes and recordings, and generated for the CAS machines' supported baud rates) |
| CoCo ROM pack | never | never |

## The recovery journal

Checkpoints keep unsaved work in a journal in local data, not in an image or library. Changes since the last
committed checkpoint can still be in memory only.

### What it holds

`%LOCALAPPDATA%\Retrocore\Recovery\<machine id>\` ([the places](MachineFiles.md#the-places)):
- `session.json`: the machine file, the PC, the host's process id and start time, when the session started, and
  whether it ended cleanly;
- for each medium, by its medium id, numbered snapshots that are never rewritten, and `journal.json`, which names
  the latest committed snapshot of each medium with its source and baseline, and the machine's ejected media.

**Snapshots are lossless, and real images**, in the format that holds everything for the kind of medium, whatever
the source's format:

| Medium | Snapshot format |
| --- | --- |
| Disk II | WOZ2 |
| 3.5-inch disk, ProFile, slot 7 | 2MG, keeping the source's header when it had one |
| TRS-80 and CoCo floppies | DMK |
| TRS-80 and CoCo tapes | CAS, with the bytes the recorder's buffered bits make so far, as stopping it would append them, taken without flushing the recorder |
| Apple-1 tapes | its half-cycle lengths, the one format of Retrocore's own, as no standard one is exact |
| Model 100 tapes | its starting level and half-cycle lengths, as for the Apple-1 |
| Altair tapes | TAP, the bytes the 88-ACR wrote, which is all its tape holds |

### When it is written

- **Checkpoints**, every 30 seconds while a medium changed since the last. A timer tick takes a writing drive as
  it is, marked mid-write. Non-periodic requests wait for an idle moment for up to five seconds while running,
  unless joined by a timer tick.
- **The machine's own eject**, before the drive lets go.
- **Stop**: only a medium that changed since its last checkpoint is snapshotted, so stopping writes little; then
  `session.json` is marked clean. The journal is committed by writing the snapshot first and `journal.json` after
  it, replaced atomically, so a crash at any point leaves the previous state whole.
- The interval bounds crash loss when checkpoints complete on schedule. When writes fail, the disk is full or the
  work falls behind, the drive says so in its tooltip and the Drives view shows a warning.

### Starting again

- **After a clean stop**, starting the machine puts each recovered medium back in its drive, changed against its
  source. A source that changed since is a conflict the Machine view reports; a source that is gone does not stop
  the recovered copy from starting. Nothing in the journal is dropped without the user's choice.
- **After a crash**, the next Retrocore host to start finds sessions not marked clean whose process is gone (by its
  id and start time, so a reused id is not mistaken), and offers them ([the UI](#a-crash)). Recovering one adopts its
  latest snapshots as the machine's unsaved state.
- **No copy beside the machine file.** The journal stays in this PC's local data; saving a disk or tape puts its
  changes where a backup of the machine's folder, or another PC, sees them. (An `Unsaved\` mirror beside the machine
  file was built 2026-12-15 and removed 2026-12-19.)

### Built disks

A `dos` or source launch builds its disk afresh every time, so F5 always runs the code just built. If the last run
changed its built disk, that disk is not put back: it stays in the history, and one notice says so, with **Save Disk
As...** ([the UI](#a-built-disk-the-last-run-changed)). At stop, a changed built disk is listed with the others, and
saving it means save as.

## History

Every medium keeps a history of versions, as Time Machine keeps a file's, and any of them can come back. It is
optional; the journal is not. It covers media only: a whole-machine snapshot (CPU, memory and devices) is a later
feature, which can name these versions rather than copy the disks.

### Versions

| A version is taken | Which keeps |
| --- | --- |
| on insert | the image as loaded |
| before and after each save | the revision the save replaces (the backup), and what it wrote |
| at each checkpoint that changed the medium | what the journal checkpointed |
| when the session stops | the disk as the session left it |
| before a revert, a restore or a discard | what those drop, which Undo restores |
| when the machine ejects a disk | the disk it ejected |
| when a launch rebuilds a built disk the last run changed | the last run's disk |

Each version records its time, what took it, the machine, its differences from the version before (by sector,
track or block, from the snapshots' changed chunks, not by decoding every track), and a pin and a label when the user
gives them. A history belongs to a medium id; Save as starts a new medium with a fresh history, and the chunks the
two share are stored once.

### Storage

In local data (`%LOCALAPPDATA%\Retrocore\History`), never in a data folder: its many small chunks would keep OneDrive
busy. Content is stored in chunks named by their SHA-256 (a Disk II track, a floppy track, 4 KB of a block image),
and a version is a small manifest of its chunks, so versions share what they have in common.

Several processes use it at once (the debug host, the language server, the standalone emulator), so:
- a version writes its chunks, then publishes its manifest atomically under a short store lock;
- thinning and clearing take the same lock, and delete only chunks that no manifest names **and** that are more than an
  hour old, so a version still being written keeps its chunks, and as it publishes it writes again any chunk a
  thinning already under way deleted;
- a reader that finds a manifest whose chunks are gone reports it rather than failing; a chunk of the wrong length is
  told as gone, and one with the wrong bytes is found as its version is read back, which then fails saying so;
- the store is not guarded against links, clock changes or other software in it (removed 2026-12-19); adding a
  snapshot again writes a chunk that is gone or of the wrong length, but one of its length with wrong bytes stays;
- the off machine reads the history but never adds to it.

### Thinning

Every version from the last hour, the newest of each hour for the last day, of each day for the last month, and of
each week before that. Never thinned: pinned versions, each medium's newest, and the version matching each image's
baseline. The size setting, 1 GB, is a **target**: thinning drops the oldest versions it may, and when what must be
kept is larger, the history says it is over its target and by how much. **Clear History** empties one medium's
history or all of them, asking first. No machine needs the history to start: the journal holds its unsaved state.

### Using a version

- **Restore to Drive** makes the disk that version, changed against its image; the disk it replaces becomes a
  version first.
- **Restore to Image** writes the version over the image, as a save does.
- **Save As...** writes it to a new image.
- **Compare with Disk** and **Compare with Previous** list the differences: by sector, track or block now, and by
  file once the media library reads the disk's filesystem.
- **Pin**, **Label...** and **Delete**.

### On, off and settings

History is on by default, and can be turned off for all media or for one disk; a disk's own choice wins and is kept with
its history in local data, so it follows the image into any machine ([decided
2026-12-11](MachineFiles.md#decided-2026-12-11)). With history off a disk keeps no versions, but the journal still keeps
its latest snapshot, a save still keeps one backup, and Undo still works, from the journal, until the next change.
Turning history off asks whether to keep or clear the versions already there.

| Setting | Default | What |
| --- | --- | --- |
| `media.history.enabled` | `true` | Keep a history of versions for each disk and tape. |
| `media.checkpointInterval` | `30` | Seconds between checkpoints while a medium changes, for the journal and the history. Not built: no code reads this setting. The interval is 30 seconds unless the `RETROCORE_CHECKPOINT_SECONDS` environment variable, which tests use, says otherwise. |
| `media.history.size` | `1024` | Megabytes the history aims to stay within. |
| `media.onSessionEnd` | `keep` | `keep` changed media and ask, or `discard` it. |

They live in Retrocore's roaming `settings.json`, which owns them ([machine
files](MachineFiles.md#settings-and-locations)); VS Code changes the history's from the Drives view's clock and gear. A
running machine takes a change at its next history request.

## Write-through

Writing each block straight to its image, as the retired AppleSharp's `FileBlockDevice` did, is a separate, later
opt-in for raw block images, after the rest is in use. Before it is offered, it needs:
- what happens to changes already in memory when it is turned on (saved first, or it is refused), and the new
  baseline when it is turned off;
- the file held for the drive alone, so the same image cannot be mounted elsewhere, and no stale warnings from the
  drive's own writes;
- a failed write shown to the guest as the drive's write error and to the user, with the saved version moved only
  after a write succeeds;
- what a checkpoint, a backup and a history version mean when the image is the medium.

AppleSharp's Disk II write-back on motor-off and its slot 7 write-through, behind its explicit writable option, went
with it when it was retired on 2026-12-13 ([decided 2026-12-11](MachineFiles.md#decided-2026-12-11)); neither moved onto
this plan.

## The debug protocol

### Answers, not errors

The outcomes a person decides on come back as successful answers, so every client gets them whole; DAP's
`success: false` carries only a message, which VS Code shows as text. A failure is kept for what nobody can act on.

```json
{ "outcome": "saved", "devices": { … } }
{ "outcome": "conflict", "medium": "m-3f9c…", "generation": 7,
  "baseline": { "length": 232960, "written": "2026-11-14T10:02:11Z", "sha256": "…" },
  "current":  { "length": 232960, "written": "2026-11-14T10:52:03Z", "sha256": "…" } }
{ "outcome": "losses", "format": "dsk", "losses": ["track 3 does not read as 16 sectors"] }
{ "outcome": "readOnly", "reason": "file" }
{ "outcome": "changed", "medium": "m-3f9c…", "differences": { "unit": "sector", "count": 14, "summary": "tracks 17-18" } }
```

Use the mount generation to keep an answer to an old prompt from acting on a new mount. An overwrite retry names
the file revision it authorizes. The language server's off-machine requests answer the same outcomes. Every client
hears them: the `supportsRetrocoreMedia` negotiation and the older-client refusal were removed on 2026-12-19, as the VSIX
and Retrocore Desktop ship with their matching host.

### `media` in `retro/devices`

```json
"media": { "label": "C:\\disks\\work.woz", "format": "WOZ", "writeProtected": false, "changed": true,
           "medium": "m-3f9c…", "generation": 7, "version": 1874, "savedVersion": 1200,
           "source": { "kind": "image", "path": "C:\\disks\\work.woz", "readOnly": null, "stale": false },
           "recovery": { "lastCheckpoint": "2026-11-14T10:52:30Z", "behind": false },
           "history": { "enabled": true, "own": false } }
```

`differences` and `saveFormats` come only when asked, on a drive's own request, as working them out is not free.

### `retro/device` actions

```json
{ "id": "disk35d1", "action": "save" }
{ "id": "disk35d1", "action": "save", "path": "copy.2mg", "format": "2mg" }
{ "id": "disk0", "action": "save", "acceptLosses": true }
{ "id": "disk0", "action": "save", "overwrite": { "sha256": "…" } }
{ "id": "disk0", "action": "eject", "discard": true }
{ "id": "disk0", "action": "revert" }
{ "id": "disk0", "action": "undo", "medium": "m-3f9c…" }
{ "id": "disk35d1", "action": "new", "format": "800K" }
{ "id": "disk2", "action": "restoreVersion", "version": "9b1e…" }
{ "id": "disk2", "action": "saveVersion", "version": "9b1e…", "path": "before-format.woz" }
{ "id": "disk2", "action": "pinVersion", "version": "9b1e…", "pinned": true, "label": "before FORMAT" }
{ "id": "disk2", "action": "history", "enabled": false }
```

- `overwrite` names the exact revision the user saw and agreed to replace.
- `eject`, `insert`, card removal and `retro/media` all answer `changed` for a changed medium until it is saved or
  `discard` is given.
- `undo` puts back what the last revert or discard dropped.
- `retro/mediaHistory` lists a drive's versions and compares two, as the History row needs; `retro/mediaEjected` tells
  the client a machine ejected a disk; `retro/mediaRecovery` lists and adopts crashed sessions for the language
  server.

On `disconnect` the host snapshots what changed since the last checkpoint, marks the session clean, and answers; it
writes no images, mirrors nothing and does not depend on a last event reaching the extension.

## The UI workflow

### What a drive shows

| State | Values | Shown as |
| --- | --- | --- |
| **Lock** | locked · unlocked | a small padlock, closed or open, in the corner of the drive's own icon, on every drive with a disk. The badge takes the activity's colour (reading, writing, seeking) |
| **Diff** | same · **changed** · **stale** · both, a conflict | at the row's end, as Git marks a changed file: `●` changed, `⚠` stale or a conflict |
| **Read-only image** | can be saved over · read-only file or folder · cache · read-only library | `read-only image` in the description, and Save As in place of Save |
| **Recovery** | up to date · behind | a warning in the tooltip and the decoration when checkpoints fall behind |

- **Icons.** Each kind of drive keeps its own picture (5.25-inch floppy, 3.5-inch floppy, hard disk, tape) and adds
  the padlock badge, drawn as custom icons for light and dark themes. Tapes have no badge: a playing tape cannot be
  written, and a recording can.
- **Inline buttons are icons**, with tooltips: VS Code shows no text there. They are `save` (or `save-as` for a
  read-only image), `eject`, and the lock toggle, which shows the disk's current state, closed or open, pressed while
  locked, so it always agrees with the badge. Its tooltip says what a click does: "Write-Protected (Click to Allow
  Writes)".
- **Always visible.** Inline buttons show only while the pointer is on a row, so the icon, the description and the
  decoration carry the state.

The mockups below draw VS Code's views in text: `▣` is a 5.25-inch floppy, `◫` a 3.5-inch one, `⛁` a hard disk and
`▭` a tape, each followed by its badge `🔒` or `🔓`; `▫` is an empty drive. Inline buttons are written as their
icons' names in brackets, `[🔓]` being the lock toggle.

```text
DRIVES   History on                                                         [🕘] [⚙] [↻]   (3)
▾ Slot 4 · ProFile card · 1 drive
    ⛁🔓 ProFile        hard1.po · block 7 · reading                         [🔓] [eject]
▾ Slot 5 · 3.5 disk controller · 2 drives
    ◫🔓 3.5 drive 1    prodos.2mg · block 412 · writing                 ●   [🔓] [save] [eject]
    ◫🔓 3.5 drive 2    system.po · read-only image                      ●   [🔓] [save-as] [eject]
▾ Slot 6 · Disk II controller · 2 drives
    ▣🔓 Drive 1        work.woz · image changed on disk                 ⚠   [🔓] [save] [eject]
    ▣🔒 Drive 2        dos33.dsk · track 0                                  [🔒] [eject]
▾ Slot 7 · Retrocore Block Controller
    ▫ Retrocore Block Controller      empty
```

- `(3)` is the badge: three media changed and not saved. Its tooltip names them.
- Drive 1's `save` will ask, as its image changed; its tooltip says so ("Save... (Modified on Disk)").
- Drive 2 loaded locked from a read-only library of master disks; a disk the same as its image has no `save`.

A changed drive's tooltip:

```text
┌──────────────────────────────────────────────────────────────┐
│ Drive 1: 5¼-inch floppy drive                                │
│                                                              │
│ work.woz (WOZ), C:\disks\work.woz                            │
│ Changed: 14 sectors on tracks 17-18, not saved to the image  │
│ Image changed on disk: 10:52 today; it was 10:02 when read   │
│ Unlocked: the machine can write it                           │
│ Last checkpoint: 10:52:30                                    │
│ Track 17, sector 4, writing                                  │
└──────────────────────────────────────────────────────────────┘
```

A drive's menu:

```text
┌──────────────────────────────────┐
│ Save                             │
│ Save As...                       │
│ Revert to Image                  │
│ Show History                     │
├──────────────────────────────────┤
│ Insert...                        │
│ Eject                            │
│ Lock (Unlock when locked)        │
└──────────────────────────────────┘
```

### Saving in each state

| State | Save |
| --- | --- |
| same | not offered |
| changed, fits, open | writes at once, keeping a backup |
| changed, lossy | asks, listing what would be lost: **Save as WOZ / DMK...**, **Save Anyway**, cancel |
| stale or a conflict | asks, with the differences: **Save As...** (the default), **Overwrite**, **Revert to Image**, cancel |
| read-only image | save as only; says why, and offers **Make Writable** for a read-only file |

A quiet save says so in the status bar for five seconds:

```text
 ✓ Saved work.woz from Drive 1; the version it replaced is kept
```

A lossy format:

```text
┌──────────────────────────────────────────────────────────────────┐
│ ⚠ games.dsk can't hold the disk in Drive 1 as it is              │
│                                                                  │
│   Track 3 no longer reads as 16 sectors, so a .dsk would lose    │
│   it. A .woz keeps every track as it is. Saving anyway keeps     │
│   the whole disk in Retrocore, still marked changed.             │
│                                                                  │
│             [Save as WOZ...]   [Save Anyway]   [Cancel]          │
└──────────────────────────────────────────────────────────────────┘
```

A TRS-80 disk reads `newdos.dsk is JV1, which can't hold side 1 or track 0's double-density sectors. DMK keeps them.`
with **Save as DMK...**.

A stale image or a conflict:

```text
┌──────────────────────────────────────────────────────────────────┐
│ ⚠ work.woz changed on disk after Drive 1 read it                 │
│                                                                  │
│   The machine changed 14 sectors on tracks 17-18.                │
│   The file changed at 10:52 today; it was 10:02 when read.       │
│   Overwriting replaces the file's changes; they are kept as a    │
│   backup.                                                        │
│                                                                  │
│   [Save As...]   [Overwrite]   [Revert to Image]   [Cancel]      │
└──────────────────────────────────────────────────────────────────┘
```

A read-only image:

```text
┌──────────────────────────────────────────────────────────────────┐
│ ⚠ system.po is a read-only file                                  │
│                                                                  │
│   Save the disk in 3.5 drive 2 under another name, or make the   │
│   file writable and save over it.                                │
│                                                                  │
│        [Save As...]   [Make Writable and Save]   [Cancel]        │
└──────────────────────────────────────────────────────────────────┘
```

An image in the cache or a read-only library says so, and offers only **Save As...** and **Cancel**.

### Revert, discard and Undo

**Revert to Image** reads the file as it is now. Neither it nor **Discard** asks; each shows a notification with
**Undo**, which puts the dropped disk back from the history, or from the journal when history is off:

```text
                         ┌─────────────────────────────────────────────────┐
                         │ ⓘ Reverted Drive 1 to work.woz; 14 changed       │
                         │   sectors were dropped.                         │
                         │                                         [Undo]  │
                         └─────────────────────────────────────────────────┘
```

### Eject

Ejecting a changed disk, and inserting over one or removing its card, ask:

```text
┌──────────────────────────────────────────────────────────────────┐
│ Save the changes to work.woz before ejecting it from Drive 1?    │
│                                                                  │
│   The machine changed 14 sectors on tracks 17-18.                │
│                                                                  │
│      [Save]   [Save As...]   [Discard]   [Cancel]                │
└──────────────────────────────────────────────────────────────────┘
```

**Save** goes through the same checks as the Save button. A disk the machine ejected itself stays under its drive,
one row for each:

```text
▾ Slot 5 · 3.5 disk controller · 2 drives
    ▫ 3.5 drive 1      empty                                                [add]
       ↳ ejected       prodos.2mg · 10:41 · ejected by the machine      ●   [save] [eject] [discard]
       ↳ ejected       scratch.po · 10:47 · ejected by the machine      ●   [save] [eject] [discard]
```

There, `eject` is "Insert Again".

### Stop

Stopping never waits. Afterwards one notification lists what changed:

```text
                         ┌─────────────────────────────────────────────────┐
                         │ ⓘ Apple IIe stopped with 2 disks not saved:      │
                         │   work.woz, prodos.2mg. They are kept.           │
                         │                                                 │
                         │               [Save All]   [Review]   [Discard] │
                         └─────────────────────────────────────────────────┘
```

**Save All** saves each in turn, and a disk that needs a prompt asks; **Discard** has Undo; dismissing keeps them.
A quick start adds **Save as Machine...** ([machine files](MachineFiles.md#the-hosts)).

### A built disk the last run changed

```text
                         ┌─────────────────────────────────────────────────┐
                         │ ⓘ Drive 1 has a fresh build of hello.s. The     │
                         │   last run's disk had changes; it is in History. │
                         │                                                 │
                         │                    [Save Disk As...]   [Show]   │
                         └─────────────────────────────────────────────────┘
```

### A crash

When a host starts and finds a session that did not stop cleanly:

```text
                         ┌─────────────────────────────────────────────────┐
                         │ ⚠ Apple IIe for Work did not stop cleanly at     │
                         │   10:52. 2 disks had changes, the last kept at   │
                         │   10:52:30.                                     │
                         │                                                 │
                         │                 [Recover]   [Review]   [Discard] │
                         └─────────────────────────────────────────────────┘
```

**Recover** makes them the machine's unsaved disks, shown on the machine while it is off; **Discard** asks once,
as no Undo can follow a choice made for a session that is gone.

### The off machine

```text
MACHINE
▾ 🖥 Apple IIe        Enhanced, 65C02 · off · 2 disks not saved
DRIVES                                                                                     (2)
▾ Slot 5 · 3.5 disk controller · 2 drives
    ◫🔓 3.5 drive 1    prodos.2mg · kept from the last run              ●   [🔓] [save] [eject]
    ▫ 3.5 drive 2      empty                                                [add]
▾ Slot 6 · Disk II controller · 2 drives
    ▣🔓 Drive 1        work.woz · kept from the last run                ●   [🔓] [save] [eject]
    ▣🔒 Drive 2        dos33.dsk                                            [🔒] [eject]
```

Starting it again boots with those disks as they were left, still changed.

### The History row

Each drive with a disk has a **History** row among its details:

```text
▾ ▣🔓 Drive 1       work.woz · track 17 · writing                    ●   [🔓] [save] [eject]
    Image            C:\disks\work.woz (WOZ 2)
    Changed          6 sectors on track 17, not saved
  ▾ 🕘 History       14 versions                                               [🕘] [⚙]
      ● now          not saved · 6 sectors on track 17
        10:52:30     checkpoint · 2 sectors on track 17                    [restore] [compare]
        10:52:00     checkpoint · 8 sectors on tracks 17-18
      📌 10:43        saved to work.woz · before FORMAT
        10:31        saved to work.woz
        09:58        inserted
      ▸ Yesterday    5 versions
```

A version's menu has **Restore to Drive**, **Restore to Image**, **Save As...**, **Compare with Disk**, **Compare with
Previous**, **Pin**, **Label...** and **Delete**. Compare opens a read-only document:

```text
work.woz: 10:31 (saved) against now (not saved)

Track 17   sectors 3, 4, 9            changed
Track 18   sectors 0, 1, 2            changed
Track 18   sector 11                  unreadable now
```

### Turning history on and off

A **clock**, lit while history is on and grayed while it is off, turns it on and off, and a **gear** opens its
settings: in the Drives view's title bar for all media, and on each History row for that disk. The row's own icon is
the clock too, so a disk's state shows without the pointer on it.

```text
DRIVES   History on                                                         [🕘] [⚙] [↻]
DRIVES   History off                                                        [🕘̸] [⚙] [↻]
```

```text
  ▾ 🕘 History       14 versions                                               [🕘] [⚙]
    🕘̸ History       off for this disk                                         [🕘̸] [⚙]
    🕘̸ History       off for all media                                         [🕘̸] [⚙]
```

- The clock is a toggle (VS Code's `toggled` state), and its tooltip says what a click does and how much the
  history holds: "Turn Off Media History (312 MB of 1 GB)". It writes `settings.json`'s `media.history.enabled`.
- The title bar's gear asks for the history's size, which it writes to `settings.json`. A row's gear opens a list for
  the disk:

```text
┌ History of work.woz ──────────────────────────────────────────────┐
│ 🕘 Turn Off History for This Disk                                  │
│ 🕘 Follow the Media Setting (on)                                   │
│ 🗑 Clear This Disk's History...       14 versions · 3.1 MB          │
│ ⚙ Media Settings...                  312 MB of 1 GB in all         │
└────────────────────────────────────────────────────────────────────┘
```

Turning history off asks once whether to keep or clear the versions already there. The Command Palette has **Turn On
Media History**, **Turn Off Media History**, **Media Settings** and **Clear Media History...**.

### The display panel

Its drive line shows the lock and `changed` for every drive, with no save controls; clicking a drive reveals it in
the Drives view. Its ended-session banner says how many disks were left changed.

```text
D1: track 17.00 · bit 2311/51024 · motor on · unlocked · changed | D2: track 0.00 · motor off · locked
```

## Costs

- **Memory.** A medium is held once, plus its snapshot's chunks while they are written; the baseline is a revision,
  not a copy, and Revert reads the file. Four 32 MB ProFiles cost about 128 MB, not twice that.
- **Pauses.** A snapshot copies only the chunks changed since the last one, under the session's lock; the target is
  under 5 ms for a 32 MB ProFile with a few hundred blocks changed. `WriteBit` and sector writes only mark a chunk.
- **Work.** Encoding, hashing and writing happen off the machine's thread, coalesced per medium; a medium never has
  more than one checkpoint queued, and falling behind shows in the drive.
- These are measured with several large drives and two sessions at once before the 30-second target is claimed.

## Decisions (agreed 2026-11-14)

The first round:
- **Stop keeps and asks**; nothing writes the user's images without them.
- **Save asks only when something is off**: a lossy format, a stale image or a read-only image.
- **A time-machine history of media**, optional, in local data, thinned as Time Machine thins, listed under each
  drive, with clocks and gears to turn it on and off for all media or one disk.
- **Every disk shows its lock**, and image flags are the lock; a read-only image is told in words.
- **Differences by sector now, by file later.** Open images are watched.
- **The display panel shows only the indicator.**

After the reviews:
- **Snapshots are lossless real images per kind of medium**: WOZ2, 2MG, DMK, CAS with the recorder's state, and the
  Apple-1's half-cycles, and the Altair's TAP. A save to the source's format checks what it can hold.
- **Unsaved state is a recovery journal in local data**, originally also mirrored into the machine's `Unsaved\`
  after a clean stop. The [local contract](#local-persistence-contract) supersedes the mirror decision. The machine
  file stays a description of the machine.
- **Built disks are rebuilt every launch**; a changed one from the last run stays in the history, with a notice.
- **The default lock depends on the source**: read-only images and locked libraries load locked, others as their
  image says, else unlocked. It lands with the journal.
- **Lock icons are the drive's own icon with a padlock badge**, and the toggle shows the current state.
- **One Revert to Image**, which reads the file; Revert and Discard show Undo instead of asking.
- **Every save keeps one backup**, with history on or off.
- **A lossy save leaves the disk changed**, with its full copy kept.
- **History controls stay, trimmed**: the quota is in the clock's tooltip and the gear's list, and Save as starts a
  fresh history.
- **Settings are kept in step both ways with a merge base.** Replaced on 2026-12-16: `settings.json` owns the history's
  settings, and VS Code has none of its own.
- **Saves come first**, then the journal, then the history, then machine files; write-through is separate.
- **A recording is a changed tape**, saved like a disk and kept in the journal.

### Simplified 2026-12-16

A review of where Retrocore is more guarded than a single-user app needs found most of the excess in this plan's
code. The user decided, on 2026-12-16:

1. **A smaller guarantee.** A crash loses at most one checkpoint interval, a save never corrupts an image, and an image
   changed outside Retrocore is noticed. The promise of no loss under any interleaving of processes and PCs goes, and
   with it the multi-PC and multi-process tests and the crash-at-every-step tests this plan's [Tests](#tests) table
   asks for.
2. **No `Unsaved\` mirror.** Unsaved media lives only in the recovery journal in local data, reversing the
   2026-11-14 decision above and [machine files'](MachineFiles.md#the-unsaved-mirror) mirror, built 2026-12-15.
3. **The history keeps its chunk store**, without its symlink, clock-skew and damage-repair guards; whether to replace
   the store is looked at again after that.
4. **One writer per machine's journal**, by `journal.lock`; the language server stays a writer.
5. **`settings.json` alone owns the history's settings** (built 2026-12-16, #723).

Built so far: 5, 2 (the mirror removed, 2026-12-19) and 3 (the history's guards removed, 2026-12-19); 4 held already
(`RecoveryJournal`'s `journal.lock`). Also built: an absolute local-data folder when
.NET gives an empty special folder (#726), and the guidance (the `retrocore-media-lifecycle` skill, the Tests table,
AGENTS.md; #852), and the `supportsRetrocoreMedia` flag's removal (2026-12-19). Still to do: the rest of the
confirmations' simplification, then judging whether capped copies can replace the chunk store.

## Tests

| Area | Cases |
| --- | --- |
| Format fidelity | Unchanged WOZ2 byte-exact and WOZ1 upgraded; 35- and 40-track sector images, extra quarter tracks, a ProDOS-order `.dsk`, a volume other than 254; 2MG with comment, creator data and unknown bytes; JV1 with side 1, extra sectors and marks reported; JV3 with ID track and side differing from the physical ones; JVC with each header form; DMK round trips; CAS for each supported baud rate; Apple-1 WAV timing within its stated tolerance. Bytes where byte-exact is promised, the guest's reads otherwise. |
| Recovery format | For each mutable device, a medium no source format can hold (a half-formatted track, a reformatted JVC track), snapshotted, restarted and compared with what the machine sees. No recovery uses a lossy format. |
| Detach | A changed disk under insert-over, card removal, `retro/media`, relaunch, revert and two guest ejects; a failed insert leaves the old disk. Nothing leaves without a committed copy or a discard. |
| Built disks | A `dos` launch that writes its disk, stops and launches again runs the new build, and the old disk is in the history. |
| Crash and failure | With healthy storage and continuously changing media, verify the age of the last committed checkpoint stays within one interval. This is separate from the UI's warning threshold. Kill the host between checkpoints and verify recovery in a fresh host. Verify a failed save leaves the old image intact and reports the failure, and a failed checkpoint is reported. |
| Saves and confirmations | Check that the per-image lock serializes Retrocore saves, an outside edit before save causes a hash conflict, and a mount change while a prompt is open leaves the new mount untouched. |
| Baselines | Load A, save B, edit C, revert gives the file as it is; Save As then a later write stays changed; after a lossy save the disk stays changed and restarts whole. |
| Locks | A lock-only change saves and reloads in WOZ, 2MG and JV3; read-only files apart from locks; the ProFile's failure on the Apple II and the Apple III; slot 7's lock at once, and its disk in and out while it runs. |
| Tapes | Stop and crash mid-recording with bits buffered; a failed write keeps the recording; a file created at its path meanwhile is a conflict. |
| History | Save and read versions; retry and report a failed snapshot; report an unreadable version; preserve pinned versions; verify history off still journals and backs up. |
| Machines, by digest | DOS `SAVE`, ProDOS `SAVE`, TRSDOS `SAVE` and Disk BASIC write a file, the disk is saved and its SHA-256 pinned, and the machine boots it again and reads the file. |
| Protocol | Exercise outcomes through the matching DAP client and the language server's off-machine paths. |
| Costs | Pause, throughput, memory and checkpoint lag with four 32 MB ProFiles and two sessions. |

## Phases

1. **Foundations, and the Disk II on them.** `IMedium`, `IMediumSlot` and the codecs in `Retrocore.Media`; lock changes
   counted; the sector reader's 35-40 tracks, quarter tracks, volumes and `.dsk` order; the save steps with
   snapshots, ordered commits, revision checks, retries, links and one backup; prepare to detach on every path; the
   protocol's outcomes. Today's Disk II defaults stay. Done when the Disk II saves as it does now, plus conflicts, lossy
   saves that stay changed, and every detach path, with the tests above. It lands in two parts:
   - **The media layer (built).** `IMedium` (version, lock, snapshot), `MediumSnapshot`, `IMediumSlot` (medium and
     mount generation) and `IImageCodec` with `EncodedImage`'s losses and notes. `WozDisk` is a medium: its lock
     (`IsWriteProtected`, which was `IsReadOnly`) counts as a change and is written to the WOZ image's flag, and its
     snapshot is a WOZ2 image. `WozCodec` notes a WOZ1 image becoming WOZ2; `SectorImageCodec` writes 35 to 40
     tracks and lists a track that does not read, a quarter or half track of its own, and a volume other than 254.
     `DiskIIImage` loads each format with the codec that writes it back, finding a `.dsk`'s order from DOS 3.3's
     catalog, ProDOS's directory or Apple Pascal's volume header. The debug host's `save` uses them: a lossy save
     fails with its losses unless `acceptLosses` is given, and then leaves the disk changed. A WOZ disk has 160
     quarter tracks, so no track lies past the 40th. Tests: `DiskIIImageTests`.
   - **The host (built).** `MediaActions` in the debug host keeps each disk's source (medium id, image, codec and
     baseline revision), saves step by step (snapshot, encode, commit over the baseline or the revision `overwrite`
     names, and complete only for the same disk and mount generation), and holds back a changed disk that an `eject`, an
     `insert` over it or **Remove Card** would take out; an insert reads and checks its image before the disk in the
     drive comes out, so a bad image leaves that disk. `ImageWriter` writes the temporary file and replaces the image
     (`File.Replace` on Windows, a rename elsewhere), follows links, retries sharing violations for two seconds, takes
     each image's lock in local data, and keeps one backup there. The answers are `saved`, `changed`, `conflict`,
     `losses` and `readOnly`; they went only to a client that sent `supportsRetrocoreMedia`, and an older one was
     refused, until the flag was removed on 2026-12-19. Each answer holds only for the mount it is about: a follow-up
     carries its `generation` or lists the mount in `discards`, so each of a card's changed disks is asked about, and a
     disk that went in while a question was open is never saved or let go by it. Save As replaces only the revision of
     the file the person chose, and an image deleted since is written again only once agreed. The extension's Drives
     view and Retrocore Desktop answer with modal prompts, and drop an answer for a session no longer active. The
     desktop also asks before Stop, Restart, switching machines, resetting and closing would lose a changed disk,
     holding the machine still from the first question, and asks again about a disk a lossy save left changed. A sector
     read from its second copy, after the first had a bad checksum, is a note. Tests: `MediaSaveTests`, and the Pascal
     debug adapter test's eject of its changed disk.
   - **Left for later phases.** Changing the lock alone does not yet count as a change to save: with every Disk II
     disk loading locked, unlocking one would mark it changed, so the lock joins `changed` with phase 4's default
     lock. A relaunch over a session and the session's end lose changed disks until phase 4's journal keeps them;
     saving runs on the request's thread, which is quick for a Disk II disk, until the costs are measured with the
     larger drives of phase 2. Staleness (`source.stale`) and `differences` come with phase 3's UI.
2. **Every drive saves.** The 3.5 drive with its 2MG header; the ProFile; slot 7 with a writable device and its
   lock at power-on; `FloppyDisk` writes counted; JV1, JV3 and JVC fixed; a DMK writer, and DMK on the CoCo. Done when
   each drive saves to each format it offers, reports losses, and boots again from the saved image, pinned by
   digest. It lands in two parts:
   - **The Apple II's block drives (built).** `Disk35Disk` and `MemoryBlockDevice` are media: their lock counts as a
     change to their version, and their snapshot is a 2MG of their blocks (`TwoImgContainer`), which keeps a 2MG's
     header, comment, creator data and any other bytes, so an unchanged disk wraps back to the file it read.
     `BlockImageCodec` writes bare blocks (`.po`, `.hdv`, `.img`, 3.5-inch `.dsk`) or the 2MG, with its locked flag
     as the lock, and notes a 2MG's comment and creator data dropped by a save to bare blocks. The 3.5 drive, the
     ProFile and slot 7 are `IMediumSlot`s with mount generations from `MountGenerations`, shared with the Disk II,
     and `Saved` is part of the slot; `MediaActions` saves any of them, choosing the codec from the drive's
     `SaveFormats`, which the device list gives as `saveFormats` for the clients' Save As. The ProFile and slot 7
     read 2MG too. A locked ProFile fails writes as the drive does, and slot 7 gets a writable device that loads
     locked, as today, whose ROM says it writes from the next reset after it is unlocked: the machine has no power
     cycle short of a new session. As for the Disk II, changing the lock alone is not yet a change to save.
     Tests: `BlockMediaSaveTests`, and `Test-BlockMediaDap.mjs`, where a boot block in slot 7 writes itself to a
     ProFile and to slot 7's device, which save and boot again, the image pinned by digest.
   - **The TRS-80 and CoCo floppies (built).** `FloppyDisk` is a medium: a controller changes it only through
     `Write` and `Format`, which count the change (`FloppySector`'s data is read-only), its lock counts in its
     version, and its snapshot is a DMK image, which holds every ID, mark, density, CRC error and sector order. A
     track holds what a DMK track can, at most 64 sectors in 16 KB with no gaps, more than any controller formats;
     an image with more is refused. `DmkFormat` writes IBM gaps, or none for a track too full for them. JV1 lists
     side 1, double density, sectors other than 0-9 of 256 bytes, marks other than its own, CRC errors and IDs naming
     another track; JV3 writes each sector where it lies and lists IDs naming another track or side, double-density
     marks other than `$FB` and `$F8` and sectors past two tables; JVC keeps the header it was read with (its sides
     grown to the disk's), takes a new disk's geometry from its first track, and lists what does not fit it.
     `FloppyImageCodec` writes them from the snapshot, `.dsk` as JVC on the Color Computer and JV1 on a TRS-80. IMD
     has a writer too, and a codec for a DMK or IMD image keeps its layout, which the recovery journal keeps
     compressed, so a disk saves back to the same tracks, gaps and ID offsets, or comment, modes and compression. The
     drives are `IMediumSlot`s that save (the Model I, III and 4 as `.jv3`, `.dmk`, `.imd`, `.dsk` and `.jv1`, the
     Model II as `.imd`, `.dmk` and `.jv3`, the Kaypro as `.img`, `.imd` and `.dmk`, the Color Computer as `.dsk`,
     `.jvc` and `.dmk`), and the Color Computer reads DMK. The legacy `retro/media` eject holds back a changed disk,
     as `retro/device`'s does. Tests: `FloppyMediaSaveTests`, where Disk BASIC's SAVE is saved as JVC and as DMK,
     pinned by digest, and loads and runs again in a new machine, and `Test-CocoDap.mjs`, which saves a disk through
     the protocol; `Trs80DiskSaveTests`, where each format round-trips, a Model I's write sector reaches each saved
     image, and the DMK and IMD DOS images save back byte for byte and the JV3 ones to the same sectors;
     `Trs80Model3RomTests.DosSavesAFile` and `Trs80Model2RomTests.DosSavesAFile`, where the Model III's and 4's DOSes
     and the Model II's TRSDOS and LS-DOS 6.3.1 write a file that the saved image boots with and lists; and
     `Trs80Model2RomTests.TrsdosIISavesAFile`, where TRSDOS-II 4.2 writes one on a disk from its Teledisk image, which
     is only read, so the disk saves as IMD, and that image boots with and lists it.
3. **The UI.** The badged icons, the states, the prompts, Revert with Undo, the eject prompt, host-side watching, and
   the off machine's saves. Done when every row of [saving in each state](#saving-in-each-state) works in the
   self-hosted extension. It lands in two parts:
   - **The drive rows and Save in each state (built).** The host watches each image a disk came from
     (`ImageWatcher`, a `FileSystemWatcher` on each image's folder, kept whole by a sweep every two seconds,
     checked a moment after its events settle, on its own thread rather than the machine's or the thread pool's),
     and a drive's `source` gives `stale`,
     with the `baseline` revision and the `current` one, and
     `readOnly` (`format` or `file`); a change sends `retro/devices` even while the machine is stopped. In the Drives
     view ([drives.ts](../../extension/src/drives.ts)) each drive is its own picture (5.25-inch, 3.5-inch, hard disk,
     tape) with a padlock badge in its activity's colour, drawn as SVGs written to the extension's storage; the
     row's end carries `●` changed and `⚠` stale or a conflict, as decorations; the summary says `read-only image`,
     `image changed on disk` or `image deleted`; and the tooltip names the image, whether it changed, when the file
     changed and when it was read, the lock and the head. The inline buttons are icons: the lock toggle, which shows
     the lock as it is, **Save** (which says it will ask when the image changed), **Save As...** for a read-only image,
     and eject; the menu has Save, Save As..., Insert..., Eject, and Lock or Unlock. Save asks nothing for a changed
     disk whose image is as read, and says so in the status bar for five seconds; it asks, as the plan draws, for a
     lossy format (**Save as WOZ / DMK / 2MG...**, **Save Anyway**), a stale image or a conflict (**Save As...** or
     **Overwrite**; a deleted image, **Save There Again**), and a read-only file (**Save As...**, **Make Writable and
     Save**). The display panel's drive line says `locked` or `unlocked`. Tests: `MediaSaveTests`' watcher test,
     `drives.test.ts`, and the isolated VS Code suite's `drivesView.ts`, where a Color Computer's drive row shows its
     image changed on disk and read-only as the host sees them.
   - **Revert, discard and eject (built).** `IMedium` gains `IsDirty`, `MarkSaved` and `MarkChanged`, which every
     medium had, and `IMediumSlot` `Mount` and `Unmount`, so the host can put a disk back in its drive. `revert`
     reads the disk's image again through the machine's own insert, so a bad image leaves the disk, and a changed
     disk let go of, by Revert or by an eject or insert's discard, is kept for `undo` (the device list's `undo`, by
     its id), which puts it back, asking first about a changed disk there. A drive that the machine can eject from
     itself (`IEjectingSlot`, the 3.5 drive) hands the host each disk it ejected; a changed one is kept in the
     drive's `ejected` list until it is saved, put back (`insertAgain`) or let go (`discard`, with Undo), and a save
     works on a disk out of its drive. `differences` says what a disk changed against its image, by the image's unit:
     sectors on tracks for a `.dsk`, JV1 or JVC, blocks for a block image or 2MG; WOZ, DMK and JV3 give none, and nor
     does an image changed since the disk matched it. In the Drives view, **Revert to Image** is in the drive's menu
     and in the stale prompt, and shows a notification with **Undo** ("Reverted Drive 1 to work.dsk; 14 changed sectors
     were dropped.", or "its changes were dropped" where `differences` gives none, as for a stale image); the eject,
     insert and Undo prompts for a changed disk offer **Save**, **Save As...** and **Discard**, saying what changed,
     and a discard shows **Undo**; a changed disk's tooltip says what changed once the pointer is on it; and the
     machine's ejected disks are rows under their drive with **Save**, **Insert Again** and **Discard**, counted in
     the badge. A session that ends with disks not saved says which; phase 4's journal keeps them for the next launch
     (with **Save All**, **Review** and the off machine's kept disks to come). Tests:
     `MediaUndoTests`, `drives.test.ts`, `drivesView.ts`'s revert, and `Test-CocoDap.mjs`, where a disk Disk BASIC
     wrote says it changed sectors on tracks 16-17, reverts and is undone.
4. **The recovery journal.** Medium ids, periodic checkpoints, the machine's eject, clean stop, crash
   discovery and recovery, built disks rebuilt, recordings as changed tapes, the stop and crash notifications (with
   **Save All**, **Review** and **Discard**, and the off machine's saves of the disks kept), and then the
   source-aware default lock. Done when every case in *Crash and failure*, *Detach*, *Built disks* and *Tapes*
   passes in a fresh process. It lands in parts:
   - **The journal, kept and put back (built).** Until machine files give machines their ids, a launch's
     `recoveryId` names its journal, and the extension gives each launch configuration one, kept in workspace state.
     `RecoveryJournal` keeps `Recovery\<id>\` in local data: `session.json` (the process, its start time, and whether
     the session ended cleanly), numbered snapshots in `Media\` that are never rewritten, and `journal.json`, replaced
     in one step after the snapshots it names are flushed, so a crash leaves the last commit whole; snapshots no
     commit names are removed after it. Every 30 seconds the debug host takes each changed disk's snapshot under the
     machine's lock, only for a disk whose version changed since the last, and commits it off the machine's thread;
     as the session ends or another launch replaces it, a last checkpoint closes the journal as clean. The machine's
     ejected disks are kept with their ejected ids. Each entry has the disk's medium id, drive, label and format, its
     image, the image's baseline, and the codec that writes it back (a `.dsk`'s sector order, a JVC's header). The
     next launch with that id puts each disk back after the launch and saved machine have set the machine up, as the
     medium it was (a Disk II disk from WOZ2, a 3.5 disk or block device from 2MG, a floppy from DMK), changed against
     its image; a saved disk leaves the journal, and one that cannot go back stays in it, said in the Debug Console. A
     journal is held by one process at a time, through a lock file it keeps open until it closes the journal, so a second
     session keeps none; one that cannot be read is set aside with its snapshots. One checkpoint runs at a time, from
     its snapshots to its commit. The stop notice says which disks are kept for the next launch and which are not, as
     a disk the launch built. Tests: `RecoveryJournalTests`, and `Test-CocoDap.mjs`,
     where a disk Disk BASIC wrote comes back changed in the relaunched machine, says what changed, lists its
     directory and saves to its JVC image.
   - **Crashes, the notices and the off machine's kept disks (built).** The language server's off machine opens a
     configuration's journal without taking it for a session (its `session.json` stays as the last session left it)
     and puts its disks back, marked `kept`, so the Drives view shows them after a stop as "kept from the last run";
     a change there goes through media's steps with their answers, as a running machine's does, and commits the
     journal, so a kept disk saves to its image while off and a disk saved or let go leaves the journal. The
     extension's answers go to either machine alike, a running session's or the off one, through one target. A
     session's `session.json` names its machine. The language server finds the journals whose session did not end
     cleanly and whose lock is free (`retrocore/recovery/list`), and `retrocore/recovery/resolve` recovers one (keeps
     its disks, offered no more) or discards it (its journal and the snapshots it names). Opening a journal waits two
     seconds for a host that is closing it. In the extension, the stop notice for kept disks offers **Save All**
     (each through the off machine, asking only as Save does), **Review** (the Drives view of the machine while off)
     and **Discard** (asked once, as nothing can put them back); as the extension starts, a session of the
     workspace's that did not stop cleanly is offered with **Recover**, **Review** and **Discard**. Tests:
     `RecoveryJournalTests`, and `Test-RecoveryDap.mjs`, where a debug host killed after a checkpoint leaves a
     session the language server offers, its disk shows changed on the machine while off and saves there, a second
     crash's disk is discarded, and of two hosts launching one machine only the first keeps its journal.
     `RETROCORE_CHECKPOINT_SECONDS` shortens the checkpoint for such tests.
   - **Idle moments, the machine's eject and falling behind (built).** A timer checkpoint takes a writing drive
     as it is, marked `midWrite`. Other requests wait up to five seconds while the machine runs, unless joined by a
     tick. Writing is the drive's own activity (the Disk II in its write mode, a floppy controller in a write
     command, a recorder recording, a block device just after a block). Disks that can be kept meanwhile are
     committed without waiting.
     The 3.5 drive says when the machine ejected a disk (`IEjectingSlot.HasEjected`), and the debug host checkpoints
     at once, after the slice or stop that saw it. The journal keeps, per disk, when its last commit kept it and
     whether mid-write, and why the last commit failed; `retro/devices` gives each changed disk's
     `media.recovery`, behind when its changes are not kept and commits fail or are two intervals late, and the
     Drives view marks it with a warning and says what is kept. Tests: `RecoveryJournalTests` (a Disk II in its write
     mode waits on a manual request but is taken mid-write on a tick; a failed commit leaves the last one standing
     and is behind until one goes through; a disk put back keeps when it was kept; the 3.5 drive's ejected disk),
     the extension's recovery lines and mark, and `Test-RecoveryDap.mjs` reading a running drive's `recovery`.
   - **Recordings as changed tapes (built).** Every recorder that records to a file named first is a medium's slot:
     the TRS-80's (Model I, III and 4), the Color Computer's, the Apple-1's, the Altair's and the Model 100's.
     `CassetteImage`, `AltairTape`, `Apple1Tape` and `Trs80Model100Tape` are `IMedium`s with a version, a lock, a
     snapshot, `IsDirty`, `MarkSaved` and `MarkChanged`, and their drives `IMediumSlot`s with mount generations from
     `MountGenerations`; each saves (`CassetteCodec` as CAS, `AltairTapeCodec` as TAP, `Apple1TapeCodec` and
     `Trs80Model100TapeCodec` as WAV). `record` writes the recording's file blank at once (`TapeMedia`), as the BBC's
     and the Atari's already did, so the file is the tape's image: the recording saves through `MediaActions`' steps
     and `ImageWriter` with a disk's answers, a file written at its path since it started (over the blank, or where
     the blank was deleted) is a `conflict`, and an eject, an insert or another `record` over a changed recording
     answers `changed`, through `retro/media` too. Nothing else writes it: the eject and the session's end that did,
     and the Apple-1's, the Altair's and the Model 100's `IRecordingTarget` saves of it, are gone (the Model 100 keeps
     its RAM image's). The checkpoint keeps a recording, the next launch with the same `recoveryId` puts it back in
     the recorder to play, and the stop and crash notices and the off machine's kept media include it. The TRS-80's
     recorder holds every bit until the motor stops, so its tape counts each bit heard as a change, and its snapshot
     packs the bits held so far into the bytes stopping would append, without the recorder letting them go
     (`ICassetteRecorder`), so taking one never changes what the machine sees, and a tape saved with bits held stays
     saved when the motor stops and the recorder appends the bytes the save wrote; the plan's "record of the
     recorder's state" is those bytes, as the recorder cannot go on in another machine. The Color Computer's recorder
     adds each byte as it completes, and the others each half cycle or byte. A recorder recording is `Writing` while
     its motor runs (the Altair's, which has no motor control, while it records), so a timer checkpoint keeps the
     recording as of the mid-write snapshot. Later writes may be lost in a crash. A WAV save moves each change of level
     to its sample, which the machines read the same, so it is a note, not a loss, and leaves the tape saved; the
     journal keeps the half cycles exactly. Decks with keys say so with a `keys` operation, so the Drives view and
     Retrocore Desktop tell the PET's,
     VIC-20's, BBC's and Atari's from recorders that now save too. In the Drives view a changed recording shows `●`,
     Save, Save As... and the eject prompt, which says the tape has a recording not saved, with no lock badge; the
     stop notice, the crash notice and the question before kept media are discarded count tapes as tapes (the language
     server's list of unclean journals says how many of its media are `tapes`). Tests: `TapeMediaTests` (a Model I's
     CSAVE stopped while its recorder holds every bit, which comes back as far as it got and saves; a tape saved with
     bits held staying saved as the recorder appends them; a CSAVE kept by a crashed session that CLOADs and RUNs in
     the next launch; a read-only file and a folder gone keeping the recording changed; a file written at the path,
     over the blank or after it was deleted, as a conflict; the Altair's recording through a stop, a conflict, a
     refusal and a crash; the Apple-1's half cycles kept exactly and saved as WAV with a note; the Model 100's kept
     and not written at the session's end), `Trs80Model100DebugTargetTests`, `drives.test.ts`, `Test-RecoveryDap.mjs`,
     where a Model I host killed while CSAVE records leaves its recording, which the off machine saves, and the Model
     I's, Apple-1's, Altair's and Model 100's DAP scripts, which save a recording before its eject.
   - **The source-aware default lock (built).** The host gives each disk read from an image its lock as it records
     where the disk came from (`MediaActions.Register`): a read-only image's disk loads locked, a file marked
     read-only or one under `RETROCORE_CACHE`, and any other with the lock its image stores, unlocked when the format
     stores none. A Disk II or Apple III floppy takes its WOZ's write-protection flag and a sector image loads
     unlocked (`DiskIIImage.Load`'s `writable`), where every one loaded locked; the 3.5 drive's, the ProFile's and the
     TRS-80's, Color Computer's and Kaypro's floppies already took their image's lock. An image under the cache saves
     only as another file (`readOnly`, reason `cache`, worded in the Drives view and Retrocore Desktop). A codec says
     whether its format keeps a lock (`IImageCodec.KeepsLock`: WOZ, 2MG, JV3, DMK and ATR), and a medium from
     such an image (`IImageLock`) counts a change of lock as a change to save, so the lock joins `changed` as phase 1
     left for here.
     The machine's saved state keeps a drive's `lock` only where it differs from the lock the disk loads with (which a
     save or a recovery that gives the disk another image updates), and wins, and restoring it is no change to the
     disk; a state from before gives `writeProtected`, a choice except for a Disk II's locked disk, which every one
     loaded as. Slot 7's lock stays the session's, as it loads locked whatever its image says (until slot 7's device,
     below, gives it the default lock too). A tape keeps its own lock. Tests: `DefaultLockTests` (a `.dsk` unlocked, a WOZ with its flag, a read-only file locked; the cache
     read-only, refused in place and saved as another file; a WOZ's and a JV3's lock-only change saved to the image, a
     2MG's a change and bare blocks' and a `.dsk`'s none; a restored choice no change, and saved only while it
     differs; a state from before), `Test-IIeDap.mjs`'s WOZ with its flag set, and `drives.test.ts`'s cache wording.
   - **A kept disk whose launch image is gone (built).** The off machine builds the machine without a launch image
     that is gone where the journal keeps a disk read from it and leaving it out only empties a drive
     (`OffMachine.WithoutGoneImages`): null in a list of images, or the property left out, with `diskController:
     "diskII"` (and `diskSectors: 13` for a `.d13`) for an Apple II's floppy `diskImage`, which installs the Disk II,
     and `diskController: "blockController"` for its block `diskImage`, which installs the Retrocore Block Controller
     empty (since phase 4's empty card), unless the launch gives that image the Disk II (`diskController: "diskII"`, or
     `diskBootRom` with no controller), which keeps the Disk II.
     The journal puts the kept disk back in that drive, its image told as deleted at once, and it saves there as
     another image or, once asked, over where it was, with `problems` saying the image is gone. Any other file the
     launch needs that is gone still fails it, as the machine would not be the one that ran: a ROM, an image nothing
     is kept of, an Apple II's floppy `diskImage` beside the Retrocore Block Controller the launch names, an Atari's
     `executable` and the drive 1 it boots from, and a ProFile's `image`. Tests:
     `RecoveryJournalTests` (a Model I's kept disk whose DMK is gone, shown changed and stale while off, its save a
     `conflict` with no file and then written where it was, and the launch failing once nothing of it is kept; which
     gone images are left out, by list, machine name and extension).
   - **A launch whose image is gone (built).** A launch leaves out the same gone images, by the same rules, before it
     builds the machine, so it starts with the kept disk back in its drive and says in the Debug Console that the
     image is gone. Only a launch that names a file that is not there opens the journal first, after the machine it
     replaces has let it go; it holds it while it builds the machine, so no other session takes it meanwhile, and
     claims it once the machine is built, as before, or lets it go if the launch fails. A journal another session has,
     or local data that cannot be written, leaves the launch to fail as it did; a journal that cannot be read is set
     aside as the launch looks, even when the launch then fails, and the Debug Console says so. Tests:
     `RecoveryJournalTests` (a Model I launched through the debug adapter with its DMK gone, starting with the kept
     disk changed and stale, and failing with a journal that keeps nothing of it).
   - **The machine's own eject, through a running machine (built).** A program on an enhanced IIe, launched through
     the debug adapter, writes a block of the 3.5 drive's disk and ejects it with SmartPort's CONTROL eject; the
     journal keeps the ejected disk under its drive while the machine runs, well before the 30-second checkpoint, and
     the next launch puts it back among the drive's ejected disks, changed, with the drive's image as it was. Tests:
     `RecoveryJournalTests` (`ADiskTheProgramEjectsIsKeptAsTheMachineRuns`, which fails if the host waits for the
     checkpoint).
   - **Retrocore Desktop's journal (built).** The checkpoints are shared: `JournalCheckpoints` keeps a running machine's
     changed media every 30 seconds and as the machine ejects a disk, one checkpoint at a time, taking snapshots
     under its host's lock. The debug host and Retrocore Desktop each run one. Until machine files give machines
     ids, the app's one machine, kept in its settings, has a recovery id kept
     beside it (`desktop.recoveryId`, `desktop-` and a GUID), made with the settings' first machine and kept as the
     machine shown changes; a `--machine` start of another machine takes a new one, or, as below, its own back from a
     machine set aside, and sets the last one aside. Each `MachineHost` holds the journal from building the machine to
     disposing it, so the machine while off opens it only to look, as the language server's off machine does (gone
     launch images left out, the kept media put back over the saved machine, marked kept), claims it as it starts,
     checkpoints it while it runs, and closes it as cleanly ended as it stops or the app closes; the machine replaced
     lets it go before the next is built, and one that then fails to build is left without it. A change while off (a
     kept disk saved, or ejected and let go) commits at once. Stop, Restart and closing hold the machine still and take
     a checkpoint, then ask only about media the journal cannot keep (an ejected disk from no image, and slot 7's until
     its device, below), or
     every one when the machine keeps no journal or that checkpoint failed; Stop's notice says what was kept, with
     **Save All**, **Review** and **Discard** (asked once, and refused if the journal committed since the question).
     Switching machines and Reset Saved Machine, which ask about every changed disk first, empty the journal the app
     held (`resolve`'s discard), as another machine must not get its disks. As the app starts it looks for its machine's
     session that did not end cleanly (`RecoveryJournal.Crashed`); found, the machine waits, off, with the kept media in
     its drives, and a warning offers **Recover**, **Review** (both `resolve`'s recover) and **Discard** (asked once,
     with the revision it was asked about); starting the machine instead adopts them. A drive's row says `kept from the
     last run` and `recovery behind`, and its details say when the journal kept the disk, caught mid-write, or why it is
     behind (`MediaActions.RecoveryOf`, which `media.recovery` now comes from too). A journal another process has, a
     second copy of the app's or a debug session's with the same id, leaves the app keeping none and asking as before.
     Smoke runs and the tour keep no journal. Tests: `DesktopRecoveryTests` (a machine stopped keeps its changed WOZ,
     which is back, changed, off, after the app starts again and running, and saves; a run ended without stopping, after
     a checkpoint, offered off and recovered, discarded, or adopted by starting; switching empties the journal; the app
     and an in-process debug session never both take one id; the drive row's recovery line; the shared checkpoints with
     a host whose machine is gone).
     (Replaced on 2026-12-15 by machine files' sixth phase: a machine's recovery id is its machine file's id, and a
     `--machine` start makes a new quick start.)
   - **The ATR's lock (built).** An Atari disk loads with its `.atr`'s lock, bit 0 of the header's flags at offset 15
     (APE's read-only flag, which atari800 reads as any bit set there; checked against atari800's `AFILE_ATR_Header`
     and `SIO_Mount`, and the ATR format notes APE's flag comes from). `AtariDisk` is an `IImageLock`, its ATR writes
     the flag, and `AtariDiskCodec.KeepsLock` is true for an ATR, so a lock-only change is a change to save, as for
     WOZ, 2MG, JV3 and DMK; an `.xfd` has no header, so its disk loads unlocked and its lock is not saved. Tests:
     `DefaultLockTests` (an ATR's flag set and clear through the Atari's insert, a lock-only change saved to the flag,
     an XFD's none, and only bit 0 locking).
   - **Retrocore Desktop: the behind mark, a `--machine` start's journal and failed journal writes (built).** A
     drive's row whose changed disk's recovery is behind says `⚠ recovery behind`, in the row's own style for a
     warning (an output device's row says `⚠ the file could not be written`), as the Drives view marks it. A
     `--machine` start of another machine sets the machine kept until then aside with its recovery id, its
     configuration and its cards and media (`desktop.setAside`, `DesktopSettings.ShowNamed`); a `--machine` start that
     names a machine set aside takes its id back. Nothing empties a set-aside journal unasked: as the app starts, each
     one that keeps disks or tapes, cleanly ended or not, is offered with **Show It**, which puts that machine back,
     off, with them in its drives, setting the machine shown aside in turn while its own journal keeps anything (asking
     first only about what its journal cannot keep, as Stop does, and offering a set-aside run that did not end
     cleanly as one found starting is), and **Discard** (asked once, with the revision it was asked about); a notice
     closed leaves it for the next start, and one whose journal is known to keep nothing is no longer set aside
     (`RecoveryJournal.Keeps`). Tests: `DesktopRecoveryTests` (the saved machine set aside by a `--machine` start,
     offered with its disk, and shown again with it, changed; a discard by a stale revision letting nothing go; a
     machine named again taking its id back, kept as the app starts again; a journal that cannot be taken as the
     machine starts, with a folder where its session file goes, leaving the machine keeping nothing, so Stop asks
     about every changed disk, and a later switch still emptying it; a journal that cannot be written, with a folder
     where its file goes, marking the row behind, and a stop whose last commit fails, which says so, `KeptAll` false,
     keeping the disk as of the last checkpoint).
     (Replaced on 2026-12-15 by machine files' sixth phase: local data's `desktop.json` names the machine files set
     aside, and `ShowNamed` is gone.)
   - **Slot 7's device (built).** Slot 7's block storage, now named the Retrocore Block Controller
     (`RetrocoreBlockController`, `Apple2BlockStorage` before; `blockController` is its device id, `diskController`
     value and saved card, `slot7` and `blockStorage` before), takes a disk while the machine runs:
     insert, eject and replace go through `IMediumSlot` as the ProFile's and the 3.5 drive's do, each a new mount
     generation, so `retro/devices` lists `insert` and `eject` for it and Retrocore Desktop and the Drives view offer
     them. The bus keeps the card (installed by the launch, with its disk or, since the empty card, without) apart
     from the disk in it. The launch's disk goes in as an insert's does (`Apple2Loader.Load` and `Insert` share the
     mount), so it has its source and the
     [default lock](#a-medium): a bare image unlocked, a 2MG with its flag, a read-only file or the cache locked; slot
     7's session lock (`KeepLockOutOfImage`) is gone, and a 2MG's lock is a change to save, as on the ProFile. A saved
     machine from before that left slot 7 locked saved no choice, as locked was its default, and cannot be told from
     one now, so it restores with the default lock; its writes stay in memory and the journal until saved. The
     rule that a built disk loads locked is left as it is. With that, the journal keeps slot 7's disk and puts it back
     at crash recovery and in the off machine, Stop and switching machines no longer ask about it when the journal
     keeps it, a saved machine keeps it as any drive's (an empty slot as null, which the restore ejects), and the
     history's Restore to Drive and Undo work for it; `LaunchMedia.FromLaunch` and `SetWriteProtected`'s `powerOn` are
     gone. The firmware question was settled from the firmware source and ProDOS's block-device contract (ProDOS 8
     Technical Reference Manual 6.3.1 and Technical Note #21): ProDOS reads `$CnFE` as it starts, to install a driver
     from its read and status bits, and neither document has it read the byte again or use the write bit, so the
     capability byte now follows the lock at once and the next-reset limit is gone; a write to a locked disk already
     answered `$2B` at once. STATUS stays as it was, reporting the size: the manual does not say that STATUS reports
     write protection, so it was not changed on a guess. An empty slot answers `$2F`, device off-line (Technical Note
     #21's error for a drive with no disk, where `$28` is a drive that does not exist, which drive 2 still answers),
     with a block count of 0. The ROM changed only where it had to: a boot from an empty slot ran what its failed reads
     left at `$0801`, so it now checks the first read's carry and goes on with the Monitor's startup scan from slot 6,
     as the ProFile's does (`BootFailed`, in the padding after the driver; the driver at `$C740` and the trailer are
     unchanged). Tests: `BlockMediaSaveTests` (the default lock and the capability byte following it while running, a
     2MG's lock saved, a read-only file locked; a disk ejected and another inserted while running, an empty slot
     off-line with a count of 0, drive 2 absent; an empty slot's boot going on with the scan; a saved machine's slot 7
     inserted and emptied), `BlockControllerRomTests` (the new bytes pinned; the compiled driver's status off-line with X and Y 0),
     `RecoveryJournalTests` (`ARunningBlockControllerDiskIsKeptAcrossACrash`: a disk the machine wrote through the port, kept by a
     checkpoint, offered after a crash, back in the next machine changed and read through the port, then saved),
     `MediaHistoryTests` (`ABlockControllerDiskRestoresToAVersionAndUndoes`: a version restored while running, read through the
     port, and Undo), and `Test-BlockMediaDap.mjs` (a locked 2MG's write refused with `$2B` and the ROM saying it does
     not write; ejected mid-run, the guest's write answered `$2F`; a bare `.po` inserted mid-run taking the next write,
     the ROM saying at once that it writes, saved and pinned by digest; the saved machine's launch booting the 2MG).
   - **An empty Retrocore Block Controller (built).** `diskController: "blockController"` with no `diskImage`
     and no `dos` installs the card with its slot empty, as `diskII` does the Disk II, for a disk to go in from the Drives view, a
     saved machine or the journal (`Apple2Machine`'s and `Apple2Bus`'s `blockController`). With it, a launch whose
     block `diskImage` is gone, of a disk the journal kept, no longer fails: the off machine and the launch leave the
     image out and ask for the card, as they do a floppy's with the Disk II (`OffMachine.WithoutGoneImages`), and the
     kept disk goes in, showing its image as deleted. An empty card's device lists insert, as one whose disk was
     ejected does. Tests: `BlockMediaSaveTests` (`ALaunchCanInstallAnEmptyBlockController`: the card empty, off-line,
     taking a disk and saved as `blockController`; no card without the option or with `dos`), `RecoveryJournalTests`
     (`ABlockControllerDiskWhoseImageIsGoneShowsWhileOff`, and the gone image's card in
     `AGoneImageIsLeftOutOnlyWhereThatEmptiesADrive`).
   - **Left for the next parts.** A library's lock (with [machine files](MachineFiles.md#libraries)). Built disks
     are done: the history keeps what the last run changed of one, with a notice (phase 5), and a built disk still
     loads locked. In Retrocore Desktop: a recovery id per machine once it keeps more
     than one (its machines become recent quick starts, each with its recovery id, in place of `desktop.machine`,
     `machineState`, `recoveryId` and `setAside`: [decided 2026-12-11](MachineFiles.md#decided-2026-12-11); built
     2026-12-15 with machine files' sixth phase); and a
     crash test that ends the app's process rather than letting go of the journal in process, which needs a way to run
     the app without a display.
5. **The history.** The chunk store with its lock and grace window, thinning to a target, the History rows, Compare, the
   clocks and gears. Done when the *History* tests pass and a disk restores to any version, running or off. *(built)*
   - **The store (built).** `MediaHistory` keeps `History\` in local data: each version's snapshot in 4 KB chunks named
     by their SHA-256 under `Chunks\`, stored once however many versions and media share them, and a manifest per
     version under `Media\<history>\`, beside the medium's `medium.json` (the image it follows and the disk's own
     choice). A version writes its chunks, touching any already there, then publishes its manifest in one step under
     `store.lock`, writing again any chunk thinning took meanwhile; thinning and clearing take the same lock and remove
     a chunk no manifest names only once it is an hour old, and leftover temporary files likewise. A manifest that
     cannot be read is listed as unreadable, and a version with chunks gone is listed with `missing` and refused when
     read. The same snapshot twice is one version. Thinning (`Thin`) keeps the last hour, the newest of each hour for a
     day, of each day for a month and of each week before, then drops the oldest it may toward the target, never a
     pinned version, a medium's newest or its newest that is its image as loaded or saved, and reports how far over what
     it keeps is. `HistoryDifferences` says what changed between two snapshots by track (WOZ2's quarter tracks, DMK's
     tracks and sides), block (2MG) or byte, and whether the lock did. The disk's own choice stays in `medium.json`
     rather than moving into machine files ([decided 2026-12-11](MachineFiles.md#decided-2026-12-11)).
   - **Taking versions (built).** `JournalCheckpoints` has a `HistoryKeeper`, so the debug host and Retrocore Desktop
     both keep the history from the looks they take for the journal: a medium as it first goes in (`inserted`, or
     `built`), each checkpoint that changed it, reusing the journal's snapshot (`checkpoint`), the session's last
     (`stopped`), what a revert, restore, discard or change in the image explorer drops (`reverted`, `restored`,
     `discarded`, `rewritten`), a disk the machine ejected (`ejected`) and what each save wrote (`saved`). Snapshots are
     taken under the machine's lock and written on
     the keeper's own thread; the stop waits up to ten seconds for them and thins. Only a session that claims its
     journal has a keeper, so the off machine never adds a version. A disk's history follows its image's path
     (`HistoryId`), so a disk inserted again, in any session, goes on with it, and the journal keeps a kept disk's
     history id; Save As starts a new history, and a built disk's history is its drive's in that machine.
   - **A built disk the last run changed (built).** When a launch builds a drive's disk afresh (a `dos` launch's, or a
     project target's booted image) and that drive's history's newest version is one the last run changed (a
     `checkpoint`, or `stopped`), the keeper takes that version again as `rebuilt` (`MediaHistory.AddAgain`, a manifest
     naming the same chunks) before the fresh build's `built`. The debug host says so in the Debug Console and sends
     `retro/rebuilt` (`{ id, drive, built, source, version, history }`), and the extension shows [the
     notice](#a-built-disk-the-last-run-changed): **Save Disk As...** saves the version through `saveVersion` with a
     path, beside the source as `hello-last-run.woz` by default for a Disk II, and **Show** reveals the drive's History
     row. Retrocore Desktop builds no disks for its machines, so it has no notice. A built disk still goes in locked, so
     the last run changed it only when the person unlocked it. A project target's image is first looked at once its boot
     is done, so one its boot already changed is kept as a `checkpoint`, with no notice.
   - **Using a version (built).** `retro/device`'s `restoreVersion` (Restore to Drive, the disk changed against its
     image unless the version is the image, the disk replaced kept in the history and for Undo, which puts it back
     without asking while the restored disk is unchanged, or, where the session keeps no history of it, as on the
     machine while off, a changed disk asked about first), `saveVersion` (Restore to Image without a path, Save As...
     with one, through `save`'s steps and answers), `pinVersion` (pin and label), `deleteVersion`, `history` (the disk's
     own choice, with `clear`) and `clearHistory`; `retro/mediaHistory` lists a drive's versions with their differences
     and sizes, compares a version with the disk, the one before or another, and takes `clearAll`, reading the settings
     from `settings.json` each time; the language server answers it for a machine while off as
     `retrocore/machine/history`. A drive's `media` has `history: { enabled, own, id }`.
     [Devices.md](../Devices.md#the-media-history) has the protocol.
   - **The UI (built).** In the Drives view each drive with a disk has a **History** row, its clock lit or crossed out,
     listing its versions (time, what took it, its label and what changed) with **Restore to Drive** and **Compare with
     Disk** inline, and in the menu **Restore to Image**, **Save As...**, **Compare with Previous**, **Pin** or
     **Unpin**, **Label...** and **Delete**; Compare opens a read-only document. The row's clock turns the disk's
     history off (asking whether to keep or clear its versions) or on, and its gear lists the disk's choices, **Clear
     This Disk's History...** with its count and size, and **Media Settings...** with the whole history's size against
     its target. The view's title has the clock for all media (asking once whether to keep or clear) and the gear; the
     Command Palette has **Turn On Media History**, **Turn Off Media History**, **Media Settings** and **Clear Media
     History...**. The clock and **Media Settings** write `settings.json`'s `media.history`, which each host reads
     itself (VS Code's `retrocore.media.history.*` settings were retired on 2026-12-16). Retrocore Desktop's menu of a
     drive that saves has **Show History...**: a version restored to the drive, with Undo, pinned or unpinned, or
     deleted.
   - **Tests.** `MediaHistoryTests` (shared chunks and the same snapshot once; a WOZ disk's versions differing by whole
     track; a manifest whose length is not its chunks' unreadable; a chunk gone reported, not failed; interrupted chunk
     and manifest writes cleaned after the grace window, and a new version keeping unnamed chunks; thinning by period;
     pinned versions over the target reported; two hosts adding, pinning, thinning and clearing at once; a running disk
     restored to any version, compared, pinned, labelled and deleted, with Undo; a version saved as another image and
     over its own, which is then the image's `saved` version; a disk changed while its history was off kept before a
     restore drops it; a cleared disk kept again at the next checkpoint, as a checkpoint; history off still journalling
     and backing up; an off machine listing the running machine's history and restoring a TRS-80 disk to each version,
     adding none; a `dos` launch whose program writes its unlocked disk, stopped and launched again with a new build,
     running the build and keeping the last run's disk as `rebuilt`, said in the console and by `retro/rebuilt`), and
     the extension's `history.test.ts` (with the notice's wording, buttons and save path).
   - **Left for later.** A revision of an image written outside Retrocore that a save replaces is kept only as the
     save's one backup, not as a version. Chunks are 4 KB of the lossless snapshot rather than a Disk II's or floppy's
     own tracks, and the differences are by track or block, not sector; by file waits for the media library's
     filesystems. The clock's tooltip cannot carry the history's size (a view title's tooltip is fixed), so the gear and
     **Clear Media History...** say it. Retrocore Desktop has no history setting of its own yet (on, 1 GB), no per-disk
     toggle, and no Save As, Restore to Image or Compare from its list. The costs with four 32 MB ProFiles and two
     sessions are still to be measured.
6. **Machine files.** The [`Unsaved\` mirror](MachineFiles.md#the-unsaved-mirror), with [machine
   files](MachineFiles.md#phases)' fourth phase. A machine file's id becomes the recovery id its launches use, with
   machine files' second and third phases. Retrocore Desktop's machines become recent quick starts, each with its
   recovery id, in place of `desktop.machine`, `machineState`, `recoveryId` and `setAside`, which are not carried over
   ([decided 2026-12-14](MachineFiles.md#decided-2026-12-14)), with machine files' sixth phase, built 2026-12-15; a
   library's lock came with their fifth, built 2026-12-15. **Mirror built 2026-12-15**, with machine files' fourth
   phase: the language server copies a cleanly stopped machine file's journal into its `Unsaved\` folder as VS Code's
   session ends, and a launch on another PC takes it in. Removed 2026-12-19, as decided on 2026-12-16.
7. **New media.** `new` for blank disks and tapes. Done when a blank 800K disk formatted under ProDOS saves as `.po`.
8. **Later.** Write-through, under [its conditions](#write-through); a `.d13` writer; WAV to CAS; the Altair's
   disks, which follow this model from the start.

Each phase updates [Devices.md](../Devices.md) and the machines' docs as it lands.
