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
- `Cpm/`, byte-identical to the system on Kaypro's CP/M 2.2 disk: the CCP, the BDOS, Kaypro's BIOS and the boot record
  ([the log](../conversions/Cpm.md)). The debugger steps through them, and the call stack names BDOS calls.
- The MBASIC dialect: CRUNCH, LIST, variables, loops, tokenized files; checked against MBASIC itself.
- `tools/Test-KayproDap.mjs` and `KayproTests`, `MbasicOracleTests`.

## Next

- **CP/M disks as a file system.** Listing, extracting, adding and deleting files are built for the Kaypro II's
  disks (`--cpm`, [Apple II](../Apple2.md#slots-and-cards)). Left: the Kaypro 4's disks, and the Drives view's file
  listing.
- **MBASIC's double precision.** FIN's scaling of a double by powers of ten, to the bit, and FOUT for LIST.
- **The rest of the hardware.** The keyboard's bell as sound; the serial port receiving from a host file or pipe;
  SIO and PIO interrupts, if any software uses them; the 81-232 ROM and the Kaypro 4's double-sided
  drives.
- **Performance.** The Kaypro runs through the Z80 core's general path; measure it with the Desktop's PGO workloads
  once a Kaypro workload exists.
