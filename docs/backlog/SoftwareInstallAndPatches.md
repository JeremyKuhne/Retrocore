# Backlog: installing software to hard disks, and patches

Status: **proposed 2026-12-26, not built.** Two later parts of the media libraries, whose own design is still being
discussed: moving software that came on floppies to a hard disk, and applying patches such as bug fixes. Both wait for
the libraries' titles and releases. Running software's own installer also waits for startup scripts.

Two rules of that design hold for both. A machine never saves over a library's image, where today only a read-only
library's are protected. So a patch changes the machine's own copy, an install changes the machine's own hard disk,
and the library's images stay as they are. And a library holds data only: a recipe or a patch is a description that
Retrocore carries out, never a program that runs on the user's computer.

## What there is

| Part | Where |
| --- | --- |
| Copying files between images of one or more systems, with their types and addresses | [`VolumeImport`](../../src/Retrocore.Hosting/VolumeImport.cs) in [the image explorer](../DiskImages.md#the-image-explorer) and VS Code's Disk Images view |
| Blank and formatted hard disks, and their partitions | [disk images](../DiskImages.md#a-hard-disks-partitions) |
| Typing commands as the screen asks for them | [`StartupRun`](../../src/Retrocore.Hosting/StartupRun.cs), for a machine's [startup script](../Devices.md#startup-scripts) and the load and run commands Retrocore Desktop knows |
| Finding an image by its SHA-256 | [`MediaReferences`](../../src/Retrocore.Hosting/MediaReferences.cs) |

Missing are a recipe that puts these together, scripts that also change disks, and anything that reads or applies a
patch.

## Installing to a hard disk

**Install to Hard Disk...** on a release asks which of a machine's hard disks to use, or makes a new one. The release's
recipe says how, in one of two ways:

- **Copy.** The files to copy, from which disk, into which directory, and what to run afterwards. It needs no running
  machine. It suits software that runs from any directory, such as many ProDOS, CP/M and MS-DOS programs.
- **Run the installer.** The software's own installer runs on the machine, with a startup script that answers it and
  changes its disks. It suits software whose installer writes settings, drivers or boot blocks.

```json
"install": {
  "needs": { "system": "ProDOS", "free": 400 },
  "copy": [{ "from": "program", "files": ["*"], "to": "GAMES/EXAMPLE" }],
  "start": { "command": "-GAMES/EXAMPLE/EXAMPLE.SYSTEM" }
}
```

- `free` is in KB. `from` names one of the release's disks.
- A copy is one step to undo, as other changes to an image are. It checks the space, the system and the names already
  taken before it writes, and says what it will do.
- What an installer will write cannot be known before it runs, so the hard disk's state from before the run is kept, to
  go back to.
- The machine remembers what was installed, from which release, so the library can show it as installed and start it
  from there.
- Software that is copy protected, or that looks for its floppy at a fixed place, may not install. A release without a
  recipe does not offer it. Retrocore does not guess one.

## Patches

A patch is an entry of its own for a release, with a name, an author, a kind (bug fix, translation, enhancement or
compatibility), notes, and the image or file it is for by SHA-256. It can come in another library than the release it is
for, so a pack of fixes can be shared without the software.

**Check Out**, which copies a release's images into a machine's folder, offers the release's patches. A release can say
which ones it suggests. The machine's copy records its
original and the patches applied, in order, so it can be made again without one of them.

Two levels, by what the patch changes:

- **A whole image.** Exact, and only right for the one image it was made from. A different dump of the same disk is
  refused.
- **A file on the disk.** Finds the file by name, checks its contents by hash, and replaces it or bytes in it. It works
  on any dump that has that file, in a format whose files Retrocore can [change](../DiskImages.md#changing-an-image), so
  it is the better way for most fixes.

A bytes patch lists each place with the bytes it expects and the new ones, and nothing is written unless every one
matches:

```json
"patches": [{
  "name": "Year 2000 fix", "kind": "fix", "author": "...",
  "file": "EXAMPLE.SYSTEM", "sha256": "...",
  "bytes": [{ "at": "0x1A3", "was": "C9 64", "now": "C9 C8" }]
}]
```

For patches others made, BPS comes first: it is reported to carry checksums of the original, the result and the patch.
IPS is reported to have none, so an IPS patch is applied only when its entry gives the SHA-256 of what it is for. Both
formats' specifications are to be read before work starts, and added to the [bibliography](../Bibliography.md).

**Make a Patch** compares a machine's changed copy with its original, and writes the difference as an entry.

## Order of work

1. File and byte patches, applied at Check Out, and made from a changed copy.
2. BPS and IPS.
3. Installing by copying.
4. Installing with the software's own installer, once startup scripts can change disks.

## Open questions

- Whether two patches that change the same file are allowed when their bytes do not overlap.
- Whether an installed program can be removed again, or only undone while nothing else has changed.
- How a bytes patch counts places in a file whose system stores a header with it, such as a DOS 3.3 binary file.
