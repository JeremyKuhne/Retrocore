# Backlog: the ColecoVision and Coleco Adam

Status: **built.** The [ColecoVision](../ColecoVision.md), NTSC and PAL, and the [Adam](../ColecoAdam.md), with its
devices, their ROM sources, SmartBASIC and the debugger, are done. What is left is below.

## Waiting for documents

Each of these needs a schematic or a maker's register description before it can be built from documents (checked
2026-12-18). Whether to go further without one is the owner's decision.

- **The ADAMlink modem.** The Technical Reference Manual names only its ports ("Optional Modem Data I/O", "Optional
  Modem Control Status" and an "Optional Auto Dialer"), not its chips or registers. A community port map (*ADAM Computer
  Detailed I/O Port Address Map* v3.2, adamarchive.org) gives it two different pairs of ports; MAME's notes give it
  `$5E`-`$5F`.
- **Third-party cards:** serial and parallel cards, hard disks, and memory expanders larger than 64 KB. MAME's port
  notes give `$40` to a parallel printer port and `$42` to the expanders' banks.
- **The 720 KB and 1.44 MB disk EPROMs**, which are third-party too.

The *EOS Programmer's Manual* and *The Hacker's Guide to ADAM* are still to fetch.

## Later

- The 320 KB disk EPROM, whose drive selects its side with port 1's bit 4. `.dsk` images of 320 KB are read already, but
  only side 0 reaches the drive.
- The center slot's expansion ROM, whose memory setting reads `$FF`.
- The printed page as a picture. The printer's output is text.
- A source for the boot block on SmartBASIC's tape.
- Converting the ROM sources, which are named and documented, to the maintained style
  ([ConvertingSources.md](../ConvertingSources.md)).
- `LSLD`, Motorola's other name for the 6801's `ASLD`. The instruction set's aliases apply to every variant, and the
  MC6800 has no `ASLD`.
- An evaluator for the 6801 in the static analysis, which treats it as an MC6800. The `$FFFF` reads of its internal
  cycles would use up the values the evaluator feeds an instruction's reads.

## Known gaps

- **The VDP's access windows** are not modeled, by MAME either, so a program that writes to the VDP too fast loses
  nothing, where a real chip would lose bytes.
- **How READY reaches WAIT on the Adam** is not known, so it runs without wait states.
- **The 6801's** bi-phase serial format, expanded bus strobes, mode 0 reset vector and standby are not modeled.
- **No oracle** covers the controllers' spinners, whose MAME inputs need its controller-select configuration and a dial
  driven from Lua, or the printer's 6801.
- **MegaCart and Super Game Module cartridges** are tested only with synthetic images. MAME's `coleco_homebrew` list has
  real ones.
