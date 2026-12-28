# Backlog: the Z80 SoftCards

Status: **agreed 2026-11-12.** The SoftCard is done on the Apple II ([Apple II](../Apple2.md)) and the SoftCard /// on
the Apple III ([Apple III](../Apple3.md#the-softcard-)), from the machine to the debugger and the extension. What is
left is below, each only if wanted.

Microsoft's Z-80 SoftCard (1980) puts a Z80 on an Apple II slot card so the machine runs CP/M. The SoftCard ///
(1982) does the same for the Apple III. Both borrow the host's memory by DMA, so the 6502 stops while the Z80 runs.

## Later

- Z80 interrupts from the DIP switches, if any software uses them.
- Apple III slot interrupts (VIA 0 CA1, VIA 1 PA4-PA5 and `$C064`/`$C065`, as MAME wires them), for a card that
  needs them.
- The line-end clock stretch (69 ns a line), if a test can tell.
- Microsoft's Premium SoftCard IIe and CP/M 3 (which wants slot 4 or 5).
- CP/M sources: the boot sector and both sides of the BIOS, the 6502's and the Z80's, are built for 2.20 and 2.20B
  ([the log](../conversions/SoftCard.md)). Left: 2.23B (63K, 1982), whose BIOS is nearly the same code at `$DA00`; the
  CCP and BDOS, which the Kaypro's sources (`Ccp.asm` and `Bdos.asm`, [the log](../conversions/Cpm.md)) should give
  with this machine's `CCP_BASE`; and mapping a booted disk's BIOS to these sources in the debugger.
- Other Z80 cards: PCPI's AppliCard, which MAME lists for both machines.
