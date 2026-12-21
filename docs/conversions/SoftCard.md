# SoftCard CP/M's BIOS: source log

`src/Retrocore.Machines.Apple2/Roms/SoftCard/`: what Microsoft wrote of CP/M for the Z-80 SoftCard, versions 2.20 and
2.20B (1980), both 44K systems. Three roots assemble byte for byte to the disks' system tracks (`SoftCardSourceTests`):

| Root | Where it runs | On the disk | What it is |
| --- | --- | --- | --- |
| `CpmBootSector.asm` | 6502, `$0800` | Track 0 sector 0 | The boot sector, which reads the loader |
| `CpmLoader.asm` | 6502, `$0A00-$13FF` | Track 0 sectors 1-10 | The 6502's half of the BIOS: the disk driver, the cold start and the I/O Configuration Block |
| `CpmBios.asm` | Z80, `$AA00-$AFFF` | Track 2 sectors 1-6 | The BIOS that CP/M's BDOS calls |

The sectors are in the loader's order, whose sectors 0-7 are the disk's even ones and 8-15 the odd ones. The 22 sectors
between the loader and the BIOS are Digital Research's CCP and BDOS, which these sources don't include.

The sources were written in the maintained style, so there is no earlier version and no rename table.

## Sources

- **The disks**: Microsoft's 1980 16-sector disk and a second 2.20 disk, whose three parts are the same, and a 2.20B
  disk. They are not in the repository; the digests are in `SoftCardSourceTests`, and `RETROCORE_SOFTCARD_DISKS` names
  the folder that the comparison tests read.
- **SOFTCARD80**: the SoftCard manual's Volume I ([Bibliography](../Bibliography.md)). Its Part II, "Software and
  Hardware Details", documents the address translation, the I/O Configuration Block, the vectors, the terminal function
  tables and how a program calls the 6502.
- **DRICPM22**: Digital Research's CP/M 2.2 sources. The names of the entries' routines, in small letters, and of
  the disk parameters are the skeletal BIOS's, and the sector blocking is its `deblock.asm` with 256-byte sectors.
- **CPM22OSM**: the CP/M manual, for the entries' names in capitals, which the jump table's comments give,
  and their contracts.
- **DOS33**, **DOS31**: Apple's DOS listings, for the names of the code CP/M's disk driver shares with DOS 3.3's RWTS.
- Microsoft's source is not published, and no one else's listing of this BIOS was read.

## How it was done

1. **Finding the parts.** The boot sector and the loader say which sectors go where. The driver's nibble routines were
   compared with the SDK's DOS 3.3 build, which gave most of `$0A00-$0CFF` and the tables.
2. **Reading the rest** from its code, each routine with the manual's or Digital Research's description of it, and the
   addresses the two halves share.
3. **Comparing.** Each root was assembled and compared with the disk's bytes in both versions.
4. **Running it.** `SourceBuiltBiosBoots` boots a disk whose three parts are the sources', with a small program where
   the CCP and the BDOS go: it reads, writes, addresses the cursor, redefines a key and warm boots.

## Decisions

The IDs are SC.

- SC-1. `VERSION_220B` (0 or 1) chooses the version. The boot sector is the same in both, and the loaders differ in
  one address, written twice in the I/O Configuration Block.
- SC-2. The nibble routines are DOS's modules (`Roms/Dos/`), as CP/M's copy has DOS 3.3's code in all but four places.
  The loader's root defines `SOFTCARD`, which those four test: PreNibble has a shorter routine of its own, PostNibble
  leaves out the count, ReadData waits four cycles more after the data field's mark, and WriteSector has an unused byte
  between two routines. DOS's roots don't define it, and their bytes are unchanged.
- SC-3. RWTS itself, the delay and the tables are not shared: CP/M's RWTS has a fixed request block, no formatter and
  its own order, so `.if`s in DOS's would hide both. `CpmRwts.asm` says where it differs, and its names are DOS's.
- SC-4. The driver's variables are in `CpmDriverEquates.asm` rather than DOS's `RwtsEquates.asm`, whose documentation is
  about DOS's RWTS and formatter.
- SC-5. `CpmLayout.asm` is included by both halves. Each address both use is written once, from `LOW_MEMORY`: 0 for the
  6502 and `$F000` for the Z80.
- SC-6. The BIOS's variables lie over its cold boot, as Microsoft laid them. They are a `.dum` at the end of
  `CpmBiosColdBoot.asm`, so the overlap can be seen in the source.
- SC-7. Bytes nothing reaches stay as data, with what they are where that can be told: the gaps of `CpmBiosColdBoot.asm`
  repeat what lies 128 bytes before them.
- SC-8. Where the code contradicts the manual, the source follows the code and says so: the punch vectors are the other
  way round (page 2-20), the IOBYTE's reader values are CP/M's own, and the 6502's X and Y are swapped in the manual's
  table (page 2-24).
- SC-9. A definition that has a historical name another SDK module gives has that module's current name too: the
  driver's are DOS's, at the top level as DOS's are, and the Apple's switches, variables and Monitor routines in
  `CpmBios.asm` have the IIe equates' and the Monitor's names, though at the Z80's addresses. With two current names for
  one old one, the editor could no longer say in any source what an old name such as CH is now. The CP/M manual's names
  of the BIOS's entries (CPM22OSM), BOOT and SETTRK among them, are in the jump table's comments for the same reason,
  and the routines' `Also:` sections have the source's (`boot`, `settrk`).

## What is uncertain or looks wrong

- The cold boot's patch for a communications card in slot 3 makes the keyboard's status routine read `$B000`, which is
  memory; the card's status is at `$E0BE`. It doesn't show, as the block's own driver answers for such a card first.
- 2.20B redefines keys for every console device, so its default vectors, copied from 2.20, would make the console input
  call itself for ever. The disk's own block has other vectors, so it doesn't happen.
- A cursor address with a row off the screen gets row 0 but the bad row's line address, so the next character goes
  off the screen; for row 24 that is into the screen hole where the disk driver keeps its track.
- When no slot has a SoftCard, the 6502's cold start tries a write to `$C085`. What would answer there is not known.

## Left

[The backlog](../backlog/SoftCard.md#later) has what may follow: version 2.23B, the CCP and BDOS, and debugging CP/M at
these sources' lines.
