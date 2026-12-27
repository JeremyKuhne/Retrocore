# The Xerox Alto's hardware: documents and findings

What Retrocore's [Xerox Alto](XeroxAlto.md) was designed from, and what was found where the documents disagree or say
nothing. A citation such as [1 6.1] is section 6.1 of document 1 below; the classes of
[`Retrocore.Cpu.Alto`](../src/Retrocore.Cpu.Alto) and [`Retrocore.Machines.Alto`](../src/Retrocore.Machines.Alto) name
the sections and sheets they follow, and hold the details. Numbers ending in B are octal.

## How it is designed

1. **The documents come first.** Each part was designed, and its tests written, from Xerox's manuals, the boards'
   schematics and what the PROM dumps hold, and the code names the section or sheet of each behavior.
2. **Permissively licensed emulators are read only afterwards**, for a part whose design is done, to check it: ContrAlto
   2's code and MAME's `alto2` device, both BSD-3-Clause. What they taught beyond the documents and the machine uses is
   credited in [THIRD-PARTY-NOTICES](../THIRD-PARTY-NOTICES) and on the class. Checking a fact needs no credit.
3. **Copyleft code is never read**: ContrAlto 1 and LCM+L's IFS (AGPL) and MAME's `alto2.cpp` driver (GPL). IFS runs as
   a separate server.
4. **Other emulators are oracles, compared by what they do.** ContrAlto 2 runs as a program and gives single
   microinstructions, boots and sessions to compare. Where it and the documents differ, the documents decide, and the
   difference is listed below.

Xerox's own microcode sources and listings gave names and facts only, and nothing of them, of the PROM dumps or of the
packs is in the repository.

## The documents

In the plans repository's `RetroCore/assets/docs/alto` unless noted; its `README.txt` gives each one's source, size and
hash. Most are on Bitsavers, in `pdf/xerox/alto`.

1. `Alto_Hardware_Manual_May79`: the *Alto Hardware Manual* (May 1979), for the Alto I and II and microcode I:24 and
   II:3, the main source; and `Alto_Hardware_Manual_Aug76`, its earlier edition.
2. The schematics: the 2K control board (`218094A_CTL2K`, with `2KCONTR.SIL` and the PROM table), the 3K RAM board
   (drawing 217812E), the display control board (216339G), the memory address board (217173G, `AIM.SIL`) and the XM's
   (216645B), the disk control board (216389H), the Ethernet board (216323G, whose faded sheet 21 is clean on PDF page
   205 of `AltoIIMaintSchem_1978`), the TriCon board (216468J) with its multiplexer (216621), and `AltoI_Schematics`.
3. `Alto_Operating_System_Reference_Manual_Oct79`: the file system ("Disks & Bfs") and BCPL's calls (4.8).
4. `AltoSubsystems_Oct79`, with *Mu: Alto Microassembler* and the assembler, `Alto_Subsystems_Catalog_Jun79` and
   `BCPL_Reference_Manual_Sep79`.
5. The Diablo drives' manuals: 81503 (Series 30) and 81603 (Series 40).
6. `BitBLT_Nov1975`, and `Reserved_Alto_Memory_Locations_Jan75`.
7. `pupSpec`, `AltoBootProto` and `copyDiskProto`: Pup and the boot and CopyDisk protocols.
8. `Tricon` and `TriconDoc`: the Trident controller. `OrbitGuide`: Sproull's *Programmer's Guide to Orbit, the ROS
   Adapter, and the Dover Printer* (April 14, 1978); no schematics of these are known.
9. In `docs/mesa`: *Mesa 6.0 Bytecodes*, *Mesa Processor Principles of Operation* and the *Mesa 4.0 Microcode Update*.
10. The PROM dumps: Bitsavers' `Alto_II_XM_Firmware.zip` and `Alto_I_Firmware.zip`, and the Salto simulator's PROM
    folder. The first also has a second ROM1 (`XM652.41`, `XM654.41` and `XM670.41` to `XM675.41`), Mesa 6.0's version
    41, which isn't built here.

## The processor

- The constant ROM is on the bus for BS 4 and up [1 2.2, as printed; the scan's text has "BS>4"].
- A branch condition goes into the NEXT of the instruction after the one that tests it [1 2.4].
- DNS stores R whatever BS is, unless IR[12] is set [1 3.4].
- Left open by [1] and chosen here: ALUF 16B and 17B give the bus, as the ALU PROM's image has it; BS 4's own source in
  a RAM-related task is nothing, so the bus is the constant; a `RDRAM` or `WRTRAM` stops the clock for no cycle more when
  the next instruction waits for memory anyway [1 8.8].
- The 2K board's PROM table has U38 and U51 in each other's places; the drawings and dumps have U38 the task counter and
  U51 the bank switch. U3 is the dispatch on IR.
- The Alto II's U3 sends ACSOURCE's S-group IR[3-7] = 1, 3 and 4 to 16B, not 5, 6 and 7 as [1 3.4] says, whose
  appendix G lists the bug. The Alto I's `DP14` follows the table. `MadTest` calls the one "old" and the other "new".
- On the Alto II only the emulator switches banks of the control store [1 8.4]; on the Alto I any RAM-related task can.

## Memory

- A flip-flop on the memory address board (a2b, `AIM.SIL-7`) turns at each store or fetch of a reference and picks the
  word of the pair. So a fetch after a store in one reference reads the other word, which the Ethernet task needs to
  interrupt.
- A store in cycle 8 of a reference, which [1 2.3] forbids, changes nothing, as the write pulse is over; Spruce does it.
- On the Alto I the memory waits for cycle 5 to store as well as to fetch, and keeps nothing: a fetch after cycle 6 from
  an even address reads 0. A new `MAR<-` waits in cycles 3 and 4 only.
- An I/O address that nothing answers reads 177777B, or 0 on the Alto I. MECR can't be read back, as nothing puts it on
  the bus.

## The display and the inputs

- A scan line is 224 cycles, from [1 4]'s 875 lines and 60 fields a second. ContrAlto's is about 234.
- `SETMODE` takes the resolution from bit 0 and the polarity from bit 1, as [1 4.2] and ROM0 have it. The "Video Bit
  Clock" sheet's names have them the other way.
- A field's first line has the first display control block's polarity, since DHT runs at the start of the retrace
  [1 4.2]. ContrAlto shows the last field's.
- The buffer's 1-word stage and shift register delay every word alike, and aren't modeled.
- A mouse step to the left and down at once moves MOUSEY by 2, as ROM0's code has it.
- Typed capitals put SHIFT down first: Bravo takes a letter small when the two go down together. The XM board's encoded
  keyboard PROMs (`A90`, `A91`) are for the older ADL keyboard.

## The disks

- `KSTAT<-` sets the checksum error flip-flop when BUS[13] is 0, which is how ROM0's 0 reports one and its 4 doesn't.
  This, and that WDINIT goes into NEXT at every one of the board's F2s in KWD, were checked in MAME's `a2disk.cpp`.
- RESET wakes the disk sector task [2, sheet 16], so its reset code runs before the boot's command is there.
- The records' places in a sector are where ROM0's own write puts them.
- Seeks take [1]'s figure 7's time, and the drive isn't ready during one [1 6.1]; ContrAlto doesn't report that. The
  operating system's try for cylinder 203, which a Model 31 lacks, therefore ends another way there.
- A Model 44's turn is 26.4 ms here. At figure 7's 25 ms a sector is too short for ROM0 to write, as the board's
  one-shot has the same parts for both drives. ContrAlto times it as a Model 31, which doesn't settle it.
- A write to a protected pack completes and changes nothing: the drive has the option, and the controller no status
  for it.
- A pack's image is 267 little-endian words a sector: its index, then the header, label and data in memory order.
- The file system's free pages are found by their labels, as the descriptor's bits are only hints [3]. The fields'
  places are those of Xerox's own packs. A pack that starts can't be made by copying files, as the operating system
  keeps the disk addresses it was installed with; copy a whole pack.
- **Trident.** The outputs' names on sheet 16's decoder are in another order than its pins; the pins are right, as
  Xerox's microcode shows. The time a drive takes to turn up to speed, and reading with the heads off the track's
  center, aren't modeled. No dump of the board's PROMs is known, so a read's delay is only short enough to start in the
  preamble. The manual's correction equation [8, section 6] comes out 2,047 bits short with the remainders as sheet 15
  gives them; `TFU` corrects the right bit from them all the same.

## The Ethernet

- The cable carries whole packets, so stations can't collide on it. The board's own collision, retry and countdown logic
  is there and tested.
- The datagrams are ContrAlto 2's, which only its source describes. IFS takes only those sent from port 42424, so the
  cable sends from the port that it listens on.
- Not yet tried: multicast on the loopback interface on macOS, for `ethernet` `computer`, and a running
  ContrAlto on one network with Retrocore's Altos.

## The printer and the music

- The Orbit's buffer never fills, as the guide doesn't give its length or speed. The adapter counts the page sync delay
  in groups of four lines, as its first version does. The paper lies where Spruce's settings, as it comes, center its
  alignment page.
- No document gives more than the addresses of the converter (177776B) and the organ keyboard (177140B-177157B). The
  converter holds each word as a level around 100000B, which is what the music needs. That the keyboard reads 0 for a
  key held is from ContrAlto 2's `OrganKeyboard.cs`.

## The microcode

- An unprogrammed microcode PROM word reads zeros on the Alto II's boards and ones on the Alto I's.
- BITBLT goes from bottom to top when DTY is at least STY, not only when it is greater [1 3.1]; its source type 2 is the
  brush of [6], the gray where the source is 1 and the destination where it is 0.
- `WRTRAM` returns as [1 9.2.1]'s PC call does, though the list there leaves it out.
- The Alto I's ROM0 has a task 6 that no document describes and nothing here wakes: it moves words between a device and
  a list of blocks at 520B.
- ContrAlto 2's ROM1 lacks a bit at 1022B, where Mesa's bounds check returns, so there the difference it tests never
  reaches L; the dump's is right. ROM1 isn't all of Mesa: RunMesa loads the double-precision codes, block transfers,
  `RR` and `WR` into the control RAM, and `MUL`, `DIV`, `BITBLT` and field cycles are in ROM0.
- Mesa's `LADRB` and `GADRB` take their operand from the next byte, though the memo calls them aligned; `RBL` (137B),
  `WBL` (140B) and `BLTL` (353B) aren't in the documents' table.
- Mesa's microcode starts a byte code at one of the same four microinstructions in ROM1 and in the control RAM, which is
  how the debugger knows one. The one for the 1K RAM never uses the alternate memory bank, so there Mesa's code is in
  the primary bank.

## Compared with ContrAlto 2

- 20,000 single microinstructions of the emulator task, from random states. ContrAlto rejects ALUF 16B and 17B, and goes
  past the manual for a DNS entered with SKIP set, which the emulator's microcode never does.
- The boots of six packs on the Alto II and two on the Alto I: the same screens and disk transfers, and the same cycles
  for the same runs of microinstructions, but for the one in which `RDRAM` and `WRTRAM` stop the clock [1 8.8], which
  ContrAlto leaves out. Its Alto I takes a new `MAR<-` in cycle 7 of a reference only.
- Fifteen sessions, among them Bravo, Laurel, Smalltalk-72 and 76, Sil and the games: the same screens, point for point.
- The first 2,600 words of the music.

The runner is in the plans repository, `RetroCore/tools/contralto-oracle`, and `RetroCore/tools/ifs-server` runs IFS.
Xerox's own diagnostics find nothing wrong either: `MadTest`, `DiEx`, `KeyTest`, `TRIEX`, the Scavenger and `OrbitTest`,
whose test 3 isn't run, as it wants jumpers on the cable.
