# Backlog: the media manager

Status: **built, but for what is below.** The image explorer in Retrocore Desktop, the `retrocore media` commands and
VS Code's Disk Images view browse, change, make, format, convert, check and compare disk, hard disk and tape images
([disk images](../DiskImages.md), which also says what each system's disks don't do yet).

Decided by Jeremy on 2026-12-21, and still the limits of the work: Apple file systems are our own code, written from the
documents; real floppy hardware is left out; assembly is viewed as a disassembly, not
edited in place. A tool under the GPL is never read, only run to compare results.

He decided on 2026-12-28 to read [ShrinkIt archives](../DiskImages.md#shrinkit-archives), which had been left out: their
disks first, then their files, read only.

## Later

- **Pictures** in the preview, such as an Apple II's hi-res screens, and their export as PNG. They are not edited.
- **Pascal areas** on ProDOS hard disks: making one, and one inside a [partition](../DiskImages.md#a-hard-disks-partitions).
- **WAV recordings of Acorn tapes**, which are neither read nor written, and blank Level I tapes.
- **Changing a file's type or address** in place. Today `media put --overwrite` with `--type` or `--address` stores the
  file again.
- **Find Missing Images** in ShrinkIt archives: it looks in .zip files, but not in these.
- **Teledisk 1.x's compression**, another scheme than the later one that is read. No image at hand uses it.
- **Teledisk images in the Kaypros' drives**, which take IMD and DMK ones.
- **Lilith volumes**, which come with [that machine's plan](Lilith.md).

## Known gaps

- **TRSDOS 2.3's listing** has not been checked against the `DIR` of the emulated machine, as most other systems'
  have been: there was no disk to try.
