# Backlog: the Model III family's and the Model II's ROMs and software

The [Model III, 4, 4P, II, 12 and 16](../Trs80Model3And2.md) run the SDK's sources of every ROM they run that has a
known good dump, byte-identical to MAME's dumps, and boot to their prompts. This is what remains for them to match
the Model I. Hardware beyond that, such as the RS-232 ports, hard disks and the Model 16's 68000, is out of its
scope; the page's [What is not done yet](../Trs80Model3And2.md#what-is-not-done-yet) lists it.

**Status:** every stage is built; what each still lacks is listed with it: MAME's `cpu_fc86` Model II boot ROM, which
needs a good dump; and the Model III's four drives to MAME's two, which keep the oracle from comparing TRSDOS 1.3's
banner.

## Stages

1. **Run the real ROMs.** Done for the first prompts: `Trs80Model3RomTests` boots the SDK's builds, the Model III and
   Model 4 through `Cass?` and `Memory Size?` to BASIC, the 4P to its drive-not-ready message, and the Model II to
   `INSERT DISKETTE`, every boot ROM version with a source among them. Writing the sources turned up two ports the
   emulation got wrong, now fixed: the Model III's RS-232 ports read `$FF`, as with no board, and the Model II's hard
   disk board's ports read zero, so versions 2 and 3 of its boot ROM boot from the floppy. The Model 4's real-time
   clock and function keys are tested against its ROM, MAME and the technical references (see
   [the Model III, 4 and 4P](../Trs80Model3And2.md#the-model-iii-4-and-4p)): F1, F2 and F3 give `$60`, `$1B` and
   `$08`, with or without shift, and match MAME. The clock was 30 Hz at both speeds; a Model 4 at 4 MHz now
   interrupts 60 times a second, as the references say (MAME, 0.264 and 0.289, keeps 30), and the interrupt
   latches only while its mask enables it. The Model 4 DOS comparisons with MAME 0.289 now run, with the images,
   and match.
2. **Boot their DOSes.** Done for the Model III family: TRSDOS 1.3 and LDOS 5.1.3 on the Model III, TRSDOS 6.0 and
   6.2 and LS-DOS 6.3 on the Model 4, and LS-DOS 6.3 on the 4P boot from DMK, JV3 and IMD images, take the date and
   list their directories (see [DOSes](../Trs80Model3And2.md#doses)). Booting them found that drive select's wait
   was only masked by INTRQ, so the ROM's NMI handler hung reading the status; INTRQ and DRQ now end it. Still open,
   the Model II:
   - **Its images.** MAME's `trs80m2` software list has the Model II's DOSes on 8-inch disks: TRSDOS 1.2, 2.0a and
     2.0b (IMD), TRSDOS-II 4.2 for the Model 16 (Teledisk) and LS-DOS 6.3.1 (DMK). The fixtures keep them in
     `trs80-disks` as `M2TRSDOS12.imd`, `M2TRSDOS20A.imd`, `M2TRSDOS20B.imd`, `M16TRSDOS42.td0` and
     `M2LSDOS631.dmk`, with the TRSDOS 2.0 set's calculator disk as `M2TDOSCALC.imd`. The
     [DOSes](../Trs80Model3And2.md#doses) table gives each one's source file and SHA-256.
   - **TRSDOS.** Done: TRSDOS 1.2, 2.0a and 2.0b boot, take the date and time and list their directories
     (`Trs80Model2RomTests.BootsItsDos`), and match MAME 0.289 through their directory listings
     (`Trs80Model3OracleTests.Model2DosMatchesMame`). They had stopped at `BOOT ERROR DM 23`. The boot code the ROM
     loads first checks the machine (at `$1404`, `DIAG`), and its DMA test copies 80 bytes to video RAM, interrupting at
     the block's end with vector `$A8` and status affecting it, then looks for the flag set by the routine its table
     names at `$AC`. Zilog's DMA puts the cause in the vector's bits 1-2, 10 for the end of a block, but ours put 01, a
     match's, so the interrupt took the table's entry at `$AA`, and the test failed with its code `23`. Since then:
     - **The PIO's bit-mode interrupt.** Done: in the same checks, ours interrupted as soon as port A's interrupt was
       enabled with the controller's INTRQ already high, where MAME's waits for INTRQ to rise, and TRSDOS's routine,
       which does not keep A, then wrote the controller `$01` where MAME's writes `$D0`. Zilog's Z80-PIO Technical
       Manual (1977, section 5.4) says "A Mode 3 interrupt will be generated only if the result of a Mode 3 logical
       operation changes from false to true", so no control word interrupts now; an interrupt that comes while the port
       is disabled waits for it to be enabled, only the mask following resets it, and none is latched until that mask is
       written (`Z80PioTests`). TRSDOS writes `$D0`, as in MAME.
     - **Writing.** Done: TRSDOS 1.2, 2.0a and 2.0b copy a file on their one disk, and the image saved back boots and
       lists it (`Trs80Model2RomTests.DosSavesAFile`). The copy had stopped with `ERROR 128`, where MAME 0.289's, given
       the same keys by hand, finishes. A trace of the ports showed why: TRSDOS checks each sector it writes by reading
       it back through a DMA search, with port A at its own code at `$0C0E`, but the DMA did not model searches and
       wrote what it read there, over TRSDOS's seek routine; the next seek then went to whatever the data register held,
       track 0, whose FM IDs a double-density verify does not find. The DMA now searches, writing nothing, compares with
       the match and mask bytes, and stops and interrupts on a match (`Z80PeripheralBusTests.DmaSearchWritesNothing` and
       `DmaSearchStopsOnMatch`).
     - **The keyboard codes.** Done: they are the keyboard ROM's (`65-1991`), checked against its tables, and so is
       its timing: a code at the end of each scan of the keys, once the last is taken, where it had been ASCII as
       remembered, every code typed, 10 ms apart. CAPS sets bit 7, which TRSDOS clears; CTRL gives `|`, `\`, `~` and
       DEL; `` ` `` has no key. MAME runs its keyboard's 8021 disabled, latching ASCII, so it is no check on them (see
       [the keyboard](../Trs80Model3And2.md#the-keyboard)).
     - **REPEAT and held keys.** Done: the screen holds the Model II's keys on the keyboard's matrix while the host's
       are down (`trs80m2/key`), and `Trs80Model2Keyboard` follows the ROM's scan a row at a time, at the cycles its
       instructions take, with its list of keys just pressed, its ring and its flags, so REPEAT with a key held sends
       the last code again about every 64 ms, as the 8021's timer overflows. Typed and pasted text still arrives as
       codes. An 8021 running the ROM with its cycles counted, in the tests, gives the same codes on the same cycles
       for keys tapped, rolled over and held with REPEAT, SHIFT, CAPS and CTRL
       (`Trs80Model2KeyboardTests.HeldKeysMatchTheKeyboardRom`), including what the ROM's `ADDC A,R2` at `$00E1` does
       to its flags while REPEAT is down without the last key: SHIFT turns LOCK on, and CTRL repeats the last code with
       no key down. The 8021's `$76` (the 8048's `JF1`, in the ROM's send loop) is run as never jumping, which gives the
       send's 294 cycles; whether the dump's `$7A` at `$00E1` is the chip's, rather than a bit flipped from `$FA`
       (`MOV A,R2`), is unchecked, as there is no second dump.
     - **The `$FF` at power-on.** Done: the keyboard sends it, as its ROM never sets its ring's tail. Every version of
       the boot ROM drops it unread as it waits for the drives (`SETTLE`), about 0.68 s after power-on, so the boot
       ROM tests, TRSDOS 1.2, 2.0a and 2.0b, TRSDOS-II 4.2 and LS-DOS 6.3.1 behave as before, writing included, and
       the MAME comparisons, where none is sent, still match.
     - **The oracle past the prompt.** Done: MAME's TRSDOS 1.2, in 0.264 and 0.289 alike, restored the drive and sought
       again 17 times in its first 30 seconds, where ours seeks once. Not the PIO, nor the controller's or drive's
       timing: MAME reads the drive's active-low two-sided and disk change signals into port A uninverted, where the
       Model II Technical Reference Manual's Table 7 gives 1 for a two-sided diskette and for a door opened since the
       last select, and TRSDOS takes bit 2 set as a changed disk. The comparison corrects MAME's port A and now lists
       the directory (see [Comparing with MAME](../Trs80Model3And2.md#comparing-with-mame)). Listing it found our clock
       gaining two seconds as TRSDOS 2.0a started: enabling the clock interrupt raised it again while the divided
       vertical sync was high, where the manual's logic latches each tick, which reading `$FE` clears, and only gates it
       (`Trs80Model2Tests.ClockLatchesEachTick`). MAME's clock still gains that way, so the seconds in the listing's
       heading are allowed to differ.
     - **Disk change.** Done: port A's bit 2 had always read 0, so a drive never reported a disk swapped. Each drive
       now latches its disk change as a disk goes in or comes out, port A shows the selected drive's, and deselecting
       a drive with a disk in clears it, as the Technical Reference Manual's Table 7 ("the selected drive has had its
       door opened since it was last selected") and Shugart's SA800 and SA850 OEM manuals give it; writing the select
       again for the same drive is no deselect (`Trs80Model2Tests.PortAShowsADiskChange`). TRSDOS 1.2 reads the bit
       before each access and, set, restores the drive and reads its description again: with a disk swapped in drive 1
       between two `DIR :1` listings it now restores drive 1 for the second, where it had sought straight to the
       directory (`Trs80Model2RomTests.NoticesASwappedDisk`). The MAME comparison's correction of port A still holds
       (see [Disk change](../Trs80Model3And2.md#disk-change)). Unchecked: whether the Model II's drives latch a door
       opened while selected, and a disk put into an empty drive, as the manual's wording has it and as here, or only
       a drive going from Ready to Not Ready while deselected, as Shugart's.
   - **LS-DOS 6.3.1 boots.** Done: from its DMK image it shows its welcome screen, takes the date and lists its
     directory (`Trs80Model2Tests.BootsLsDos`). Its boot had slowed: launched through the debug adapter at full speed,
     it reached the date prompt in 13 seconds at #32 and in 151 at `fa0b5b2`, so a launch watched for less looked blank;
     the welcome screen came up in 5 to 9 seconds throughout. By the date LS-DOS has the PIO's port A in bit control
     mode, taking the FD1791's INTRQ as an interrupt, so the PIO reads port A at every T-state, and port A's bit 1 asks
     the selected disk whether it is two-sided. #49 (`2901dbc`, found by bisecting) made `FloppyDisk.Sides` sort all the
     disk's tracks, about 5 KB allocated each time. #244 made `Sides` cheap for TRSDOS's boot, and a disk now keeps all
     its geometry as its tracks change (`Trs80Model2Tests.PioWatchingTheControllerDoesNotAllocate`). It matches
     MAME's `trs80m2` through its listing (`Trs80Model3OracleTests.Model2LsDosMatchesMame`), with MAME reading an IMD
     copy of the image, as its `trs80m2` reads no DMK.
     - **Writing.** Done: LS-DOS 6.3.1 dumps memory to a new file,
       `DUMP SAVED/CMD (START=X'7000',END=X'70FF',TRA=X'7000')` in its manual's syntax, and the DMK image saved back
       keeps its length, header and every track's IDAM pointers, and boots and lists the file
       (`Trs80Model2RomTests.DosSavesAFile`, beside TRSDOS 1.2, 2.0a and 2.0b). Compared once by hand with the
       fixture, the saved image differed only in cylinders 18 and 38. It worked as first tried, with no change to the
       FD1791, the DMA, the PIO or the DMK writer. MAME 0.289, given the same keys, shows the same listing cell for
       cell (`Model2LsDosMatchesMame`, its second row).
   - **TRSDOS-II 4.2.** Its Teledisk (`.td0`) image reads (`TelediskTests.ReadsTrsdosII`): 77 cylinders on two sides, a
     single-density boot track of 26 128-byte sectors and 16 512-byte sectors on the rest. Teledisk listed cylinder 72
     side 1 over more than one turn, 37 sectors where the track has 16, with a second, different sector 3; the reader
     keeps each sector once, and the second sector 3 (cylinder 69 side 1 lacks its sector 3). MAME 0.264 and 0.289
     refuse the image for that track (`Incorrect layout on track 72 head 1`), so it can't be compared with MAME's
     reading; its every track, sector and comment CRC holds. Saved as IMD, it boots in MAME 0.289's `trs80m2` and
     `trs80m16` with 64K to `64K Memory` and `Loading` and shows nothing more. It had been seen to show `ERROR` and
     `RE-BOOT` next, but that came from MAME's port A, uncorrected, which shows `ERROR` with 512K too; the oracle
     corrects it (`RETRO_FLIP`, see [Comparing with MAME](../Trs80Model3And2.md#comparing-with-mame)). Here, its boot
     code's PIO check stopped it at `BOOT ERROR PI 14` while the PIO interrupted as soon as port A's interrupt was
     enabled with its condition already true; since the PIO waits for the condition to arise, as MAME's does, it too
     reaches `64K Memory` and `Loading`, then runs into empty memory.

     On this machine it stops there for want of memory: with 512K it boots, takes the date and time, runs `BOOT16`
     ("Program Loaded") and lists its directory (`Trs80Model2RomTests.BootsTrsdosII`; the same test with 64K was seen to
     fail), and so does MAME 0.289's `trs80m2` with `-ramsize 512K`, from its IMD copy (below). After `Loading`, its
     routine at `$1549` selects bank 15, the last 32K bank, for the upper 32K (port `$FF`), writes `$03` to port `$DF`
     and `$80` to port `$DE`, and sets the stack to `$C000`. With 64K nothing answers in bank 15: a push is lost and a
     pop reads back `$FF`s, so the first `RET` from that stack, at `$1885` after the `CALL` at `$1952`, goes to `$FFFF`,
     where this machine reads `$FF` (`RST 38`) and runs into `$0038`; MAME reads the empty bank as `$00`, so its `RET`
     would go to `$0000`, and where it then stops, showing nothing past `Loading`, is untraced. Ports `$DE` and `$DF`
     are the Model 16's 68000 board's latches: MAME's `trs80m16` labels `$DF`'s bits A15-A22 and `$DE`'s bit 7 A14 but
     never maps the window they choose, and its `$DE` also drives the 68000's HALT and RESET (bits 2 and 3, which `$80`
     releases), with the 68000 itself disabled; this machine has no board. Before that, at `$1E29`, the loader tests
     bank 15: when it does not answer as RAM, it steps `$DF` through 7, 11 and on, at most 8 times, with `$DE` at `$84`
     for each test and `$86` after it, keeps the value before the first that fails (or the last tried), and copies it to
     `$1566`, the operand of the routine's `LD A,$03`; with 512K bank 15 answers and the probe is skipped. How a Model
     16 lays out bank 15 and the board's RAM is unchecked, as is what a real Model II's bus returns for memory that
     nothing answers. The Model 16's default memory here is 64K, the Model II's.

     Its `BOOT16` loads the Model 16's 68000 program and then stops with
     `*** 68000 Memory Fault at Page Address = 00000000 *** Boot ABORTED`, here and in MAME's `trs80m2`, neither having
     the 68000 board; TRSDOS-II carries on to its prompt. Done since:
     - **Against MAME.** It matches MAME 0.289's `trs80m2` with `-ramsize 512K` through the date, the time and its
       directory listing (`Trs80Model3OracleTests.Model2TrsdosIIMatchesMame`), with MAME reading an IMD copy that the
       media library writes from the Teledisk image at run time; MAME 0.264, run by hand, lists it too, its heading's
       time gaining as much (`12.01.44`). Only the heading's time differs: MAME's clock gains over a minute as TRSDOS-II
       boots (`12.01.41` where ours shows `12.00.24`, 24 seconds after the clock was set, and `TIME` here keeps the
       emulated time). TRSDOS-II writes port `$FF` hundreds of times a second as it boots and runs `BOOT16`, and MAME
       raises the clock's NMI again at each write that enables it while the divided vertical sync is high, reading `$FE`
       up to about 280 times a second (counted in 0.289 with a Lua tap) where 30 ticks come; the gain of two or three
       seconds that TRSDOS 1.2 and 2.0 show is the same bug. The comparison checks the heading's time here against the
       time since the clock was set and takes MAME's.
     - **Writing.** It copies a file on its one disk (`COPY BIGBEN:0 TO SAVED:0`, asking for the source and destination
       disks in turn), as MAME 0.289's does with the same keys, and the disk saved as IMD boots and lists it
       (`Trs80Model2RomTests.TrsdosIISavesAFile`); saving it back to the Teledisk image answers `readOnly`. Neither
       turned up an emulation bug.
3. **An oracle.** Done: `Trs80Model3OracleTests` compares video RAM with MAME's `trs80m3`, `trs80m4` and `trs80m2` after
   the same keystrokes. It covers BASIC on the Model III and 4, the five DOSes, from seven images, booting and listing
   their directories, versions 1, 2, 3 and 5 of the Model II's boot ROM asking for a diskette, and TRSDOS 1.2, 2.0a and
   2.0b, LS-DOS 6.3.1 and TRSDOS-II 4.2 on the Model II booting, taking the date and listing their directories, LS-DOS
   also after writing a file (see [Comparing with MAME](../Trs80Model3And2.md#comparing-with-mame)). Still open: the
   Model III's drive count. Here it has four drives and MAME's `trs80m3` two, so TRSDOS 1.3's banner shows `Number of
   Drives = 4` here and `2` there, and the comparison waits for the screen after `DIR`, which no longer shows it.
   Comparing an early screen, such as that banner, needs one side changed to match: this Model III given two drives,
   or MAME's four.
4. **ROM sources.** Done: `Model3.asm` (sharing Level II's BASIC through `Level2.asm`), `Model4PBoot.asm`,
   `Model2Boot.asm` and the character generators, with each build's `Keeps:` contracts checked by its own `MODEL`.
   The Model III's Level I ROM (`8040032`) is `Level1.asm` with `MODEL = 3`, and a Model III launches with it. Still
   open: MAME's `cpu_fc86` Model II boot ROM, version 4, which MAME lists with no good dump known; its source can't be
   written until there is one.
5. **1500 baud cassettes.** Done: `CSAVE` and `CLOAD` at 1500 baud on the Model III and 4, timed as the ROM's source
   writes and reads, and high-speed CAS images.
6. **Writing disk images back**, for every TRS-80, in their own formats. Done, with
   [saving media back to images](MediaPersistence.md): the Model I's and the Model III family's floppies save as JV3,
   DMK, IMD, DSK or JV1, and the Model II's as IMD, DMK or JV3. A DMK or IMD image keeps its layout, so the DMK and IMD
   DOS images save back byte for byte unchanged, and the JV3 ones to the same sectors (`Trs80DiskSaveTests`). TRSDOS
   1.3, from its DMK and IMD images, LDOS 5.1.3, TRSDOS 6.0 and 6.2 and LS-DOS 6.3 write a file that the saved image
   boots with and lists (`Trs80Model3RomTests.DosSavesAFile`), and so do TRSDOS 1.2, 2.0a and 2.0b and LS-DOS 6.3.1
   on the Model II (`Trs80Model2RomTests.DosSavesAFile`), LS-DOS's DMK image keeping its IDAM pointers, and TRSDOS-II
   4.2, whose Teledisk image saves as IMD (`Trs80Model2RomTests.TrsdosIISavesAFile`). TRSDOS 1.3's `DUMP` takes bare
   hexadecimal addresses ([DOSes](../Trs80Model3And2.md#doses)).
