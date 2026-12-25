# Backlog: the media library and explorers

Status: **in part.** Step 2 of the [order of work](#order-of-work), media slots that save, is built, as [saving media
back to images](MediaPersistence.md) planned it. For the explorers, the shared codecs are built (2026-12-16, #716):
lossless JV3 and DMK sector patchers, a ProDOS volume model that reads files and directories and writes files, and the
media-file contracts every explorer format shares. CP/M disks have theirs, `CpmVolume`, and a command over it, `--cpm`
(2026-12-22), for the SoftCards', Kaypro II's and 4's, Altair's and Model 4's; the Adam's and C128's are open. The
explorers, the filesystem layer's interface and the command line are now planned in [the media
manager](MediaManager.md) (2026-12-21), which replaces the parts of this plan that differ: Apple file systems are
Retrocore's own code from the documents, so there is no CiderPress2 adapter. The table below is what there was when this
plan was written. [`Retrocore.Media`](../../src/Retrocore.Media) then held only what the machines need to run. This
design turns it into a library for reading, writing and browsing retro media.

## What exists

| Type | For |
| --- | --- |
| `IBlockDevice`, `MemoryBlockDevice` | The Apple II's slot 7 ProDOS block device, the Retrocore Block Controller. |
| `WozDisk`, `DiskTrack`, `DiskBitWriter`, `SectorDiskConverter` | Disk II bit-level tracks, from WOZ or from DOS-order, ProDOS-order and 13-sector (`.d13`) sector images. |
| `DosDisk`, `DosFile`, `DosFileType` | Building bootable DOS 3.3 and 3.2 disk images and files. |
| `FloppyDisk`, `FloppySector`, `Jv1Format`, `Jv3Format` | Model I floppies as sectors with their IDs, density and marks. |
| `CassetteImage` | Model I CAS tapes. |

The debugger reads unadorned ProDOS-order (`.po`) images itself, as their 512-byte blocks in order.

## The model

Three layers, each usable without the ones above it:

1. **Images.** A format reads and writes a container: WOZ, 2MG, DSK/DO/PO, NIB, JV1, JV3, DMK, IMD, HFE, CAS, WAV. Formats
   are found by content first and extension second, report what they could not represent, and keep unknown chunks so a
   round trip loses nothing. Teledisk (`.td0`) is read, not written (`TelediskFormat`): normal images and those packed
   with Teledisk 2's "advanced compression" (`td`, LZSS with adaptive Huffman coding, `TelediskLzhuf`), with every CRC
   checked; a disk read from one saves as another format, such as IMD. Applesauce A2R flux images (`.a2r`, versions 2
   and 3) are read, not written, too (`A2rImage`, `A2rFormat`), as SuperCard Pro's (`.scp`, `ScpImage`) and KryoFlux's
   (`track00.0.raw`, `KryoFluxImage`) are: decoded as a Western Digital controller reads FM and MFM, the best of each
   track's revolutions, or for an Apple II's, a Lisa's or a Macintosh's own disks as the bits of each track (`AppleFlux`), a Commodore's as those of its zones (`CommodoreFlux`) and an Atari 8-bit's as an ATX has it (`AtariFlux`). Still open: Teledisk 1.x's compression, another scheme, which no image here uses; and the TRS-80
   drives alone take Teledisk, not the Kaypro's.
2. **Physical media.** What a drive sees:
   - flux or bit tracks (`DiskTrack`);
   - sectored tracks with IDs, density, deleted marks and errors (`FloppyDisk`);
   - blocks (`IBlockDevice`);
   - tape bit streams (`CassetteImage`).

   Converters move between them where that loses nothing, and say what is lost where it does.
3. **Filesystems.** A volume over physical media, with directories, files and file attributes. All are our
   own, from the documents. Writes go through the filesystem, so a
   change to a file updates the disk the machine sees.

A **media slot** connects a machine to media: a drive, a cassette deck, a slot device. A slot accepts the
physical kinds its hardware reads, notifies its machine of changes, and tracks whether the media is dirty so
the host can save it back. The debugger's `retro/media` request and the Model I's tape and disk commands become
its first clients, and the Apple II's Disk II and block device move onto it.

The [device model](../Devices.md) is the read side of this already: each machine lists its drives with their
media, head and activity, and whether the machine has changed the media. A slot adds the media library's
images behind those devices, so inserting takes any format the library reads and a changed disk can be saved
back to its image.

## Explorers

The explorer window, its command line (`retrocore media`), its phases and the later VS Code view are
[the media manager's plan](MediaManager.md).

## Order of work

1. The three-layer interfaces, with what exists today moved behind them.
2. Media slots, with dirty tracking and save on eject; then the Model I's disk write-back. These are planned in
   full, for every machine, in [saving media back to images](MediaPersistence.md).
3. The filesystems, commands and explorers, by the [media manager's phases](MediaManager.md#phases).

## Testing

Format round trips are byte-exact, and the tests carry their own fixtures, built in code like the Model I's
JV1-to-JV3 boot test. Images we may not distribute stay external, like the ROM dumps. The NEWDOS/80 image
already serves for a directory listing, which must match what `DIR` prints on the emulated machine.
