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

Done since: files on CP/M disk images (`CpmVolume` and the `--cpm` command, [Apple II](../Apple2.md#slots-and-cards)), and ZEXDOC and
ZEXALL under SoftCard CP/M (`SoftCardExerciserTests`), both 2026-12-22. The explorers' views over CP/M disks are the
[media manager](MediaManager.md)'s.

## Decisions

Agreed 2026-11-12 ("Looks right"):

- The Z80 is its own debugger thread, not a CPU thread that changes ISA when the bus changes hands.
- The SoftCard models the 6502's refresh cycle after each M1, with two T-states per Apple cycle. An option leaves the
  refresh out, so the oracle test can match MAME. The SoftCard /// starts with it off, as no source says it has one.
- The SoftCard is a card added in the Machine view (the Retro Devices view when decided), or with the launch's
  `softCard`, not an entry in the Run and Debug dropdown (decided 2026-11-12). The SoftCard /// follows suit, with
  `softCard3`.
- Each fixture download is approved on its own, with its site, file and checksum, and saved under
  `%USERPROFILE%\Retrocore`, never committed.

Agreed 2026-11-20 ("Approve, hide switch"):

- The SoftCard ///'s refresh-read switch is not shown: no source says the card has one, and the Apple III's video
  refreshes its RAM.
- The SoftCard /// thread is "SoftCard /// Z80"; a Z80 source launched on it keeps the bus until its `OUT ($00),A`,
  with the supervision timer off.
