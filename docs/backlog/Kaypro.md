# Backlog: the Kaypro II

Status: **first pass done 2026-11-16.** The Kaypro II runs CP/M 2.2 and MBASIC from disk images, from the SDK's
sources of its monitor ROM and character generator, with the CPU and BASIC threads, Retrocore Memory's banks, the
display, drives, the extension's and Desktop's machine entries, and MBASIC as a BASIC dialect
([Kaypro.md](../Kaypro.md)).

## Done

- `Retrocore.Machines.Kaypro`: the machine, banked memory, the system PIO, the SIO's keyboard channel (the shared
  `Z80Sio` gained a receive buffer), the FD1793 with its HALT-gated NMI, and the display.
- Raw Kaypro disk images (`KayproFormat`), read and saved, beside IMD and DMK.
- `Kaypro2.asm` and `Kaypro2CharacterGenerator.asm`, byte-identical to 81-149C and 81-146A.
- `Mbasic/`, byte-identical to MBASIC.COM 5.21: 19 modules following GW-BASIC's, in the maintained style, every
  routine documented, with Microsoft's names from GW-BASIC's source and Level2.asm in `Also:`. Where each name came
  from is in [the naming log](../conversions/Mbasic.md).
- The MBASIC dialect: CRUNCH, LIST, variables, loops, tokenized files; checked against MBASIC itself.
- `tools/Test-KayproDap.mjs` and `KayproTests`, `MbasicOracleTests`.

## Next

- **CP/M's sources.** The system tracks of the Kaypro's CP/M 2.2 disk: the boot record, CCP, BDOS and Kaypro's BIOS,
  byte-identical, so a CP/M program's calls step into CP/M's source as an Apple II program's step into DOS 3.3's.
  `CpmBdos` call names for the Z80 call stack, as `SosCalls` names SOS's.
- **CP/M disks as a file system.** Listing, extracting, adding and deleting files are built for the Kaypro II's
  disks (`--cpm`, [Apple II](../Apple2.md#slots-and-cards)). Left: the Kaypro 4's disks, and the Drives view's file
  listing.
- **MBASIC's double precision.** FIN's scaling of a double by powers of ten, to the bit, and FOUT for LIST.
- **The rest of the hardware.** The keyboard's bell as sound; the serial port receiving from a host file or pipe;
  SIO and PIO interrupts, if any software uses them; the 81-232 ROM and the Kaypro 4's double-sided
  drives.
- **Performance.** The Kaypro runs through the Z80 core's general path. The Desktop's profile trains on it, idle, since
  2026-12-21, which made it about 2.5 times as fast natively
  ([measurements](CoreOptimization.md#the-desktops-profile-trained-on-the-other-machines-2026-12-21)).
