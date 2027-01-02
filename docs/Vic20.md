# The Commodore VIC-20

Retrocore's VIC-20 is [`Vic20Machine`](../src/Retrocore.Machines.Commodore/Vic20/Vic20Machine.cs): a cycle-exact NMOS
6502 with the VIC-20's memory map, the VIC (the 6560 on NTSC, the 6561 on PAL) for its screen, sound and paddles, two
6522 VIAs, the keyboard and joystick, the Datasette, cartridges and RAM in the expansion port, and the serial bus with
1540 and 1541 drives. Its BASIC, kernal and character ROM are SDK sources that assemble byte-identically to the chips,
so it needs no dumps, and neither do its drives.

This guide covers what it emulates, its ROMs and their sources, and how to debug on it.
[The backlog](backlog/Commodore.md) has what is left, with the 64 and the 128.

## The machine

| Area | Addresses | Emulated |
| --- | --- | --- |
| RAM | `$0000-$03FF`, `$1000-$1FFF` | The built-in 5 KB. Unexpanded, BASIC's program starts at `$1001` and the screen is at `$1E00`. |
| 3K expansion | `$0400-$0FFF` | RAM1-RAM3, as the VIC-1210 adds; BASIC then starts at `$0401`. |
| Blocks 1-3 | `$2000-$7FFF` | 8K each, as the VIC-1110 and VIC-1111 add. With block 1, BASIC starts at `$1201` and the screen moves to `$1000`. |
| Character ROM | `$8000-$8FFF` | 901460-03: the upper-case and graphics set and the lower-case set, each followed by its reversed copy. |
| VIC | `$9000-$900F` | Repeated to `$90FF`. |
| VIAs | `$9110`, `$9120` | Address bit 4 selects VIA 1, bit 5 VIA 2. |
| Colour RAM | `$9400-$97FF` | 1K of four bits, one nybble for each character of the screen. |
| Block 5 | `$A000-$BFFF` | Where cartridges go; BASIC does not use it as RAM. |
| BASIC | `$C000-$E47B` | BASIC 2, 901486-01, which runs on into the kernal's chip. |
| Kernal | `$E47C-$FFFF` | 901486-06 (NTSC) or -07 (PAL): the screen editor and keyboard, the serial bus, RS-232, the tape, the files and channels, start-up and the jump table. |

What nothing answers reads as the byte the VIC fetched last, as on the real machine.

Debugger memory inspection reads current keyboard, joystick, cassette sense and serial pin levels without driving
serial lines or sampling VIA edges. It does not acknowledge flags, release handshakes, clock the shift register
or advance timers; normal CPU reads and device ticks retain those effects. Enabled VIA input latches still read
their captured values.

**CPU.** The 6502 runs at the VIC's dot clock divided by four: 1,022,727 Hz on NTSC (the 14.318 MHz crystal divided by
14) and about 1,108,404 Hz on PAL (4.434 MHz divided by 4). The VIC fetches in the half of each cycle the 6502 does
not use, so it never stops the processor.

**Video.** The 6560 draws 65 cycles by 261 lines, the 6561 71 by 312, four dots each cycle. The text window is its
registers' size, 22 columns by 23 rows at power-on, of 8 × 8 or 8 × 16 characters, from the character ROM or RAM, with
multicolour and reversed characters, the border and background, and MAME's palettes. The window's columns are taken at
each line and its rows at each frame, as MAME takes them.
[`Vic6560`](../src/Retrocore.Machines.Chips/Vic6560.cs)'s remarks list where it still differs from MAME.
On NTSC, the panel's **Color TV** (`"screen": "tv"`) shows colors running into their neighbors, as a television does. The
dots are wide enough to stay sharp, and false colors are evened out from frame to frame, as on the
[64](C64.md), whose page gives the limits.

**Sound.** Three square-wave voices and noise, with MAME's periods and noise generator, mixed in stereo.

**Interrupts.** VIA 2's interrupt is the IRQ, its timer 1 the 60 Hz jiffy clock and keyboard scan. VIA 1's is the
NMI, so RESTORE interrupts through its CA1, and RUN/STOP with RESTORE warm starts the kernal.

**Keyboard and joystick.** The 64-key matrix on VIA 2's ports, RESTORE on VIA 1's CA1, and the joystick on VIA 1's
port A and VIA 2's PB7. The paddles are the VIC's.

**Tape.** The Datasette at the machine's clock: VIA 2's CA1 reads the tape, its PB3 writes, and VIA 1 senses the keys
and runs the motor. Tapes are TAP images (which save for the VIC-20, machine 1, at the video standard's clock), WAV
recordings, a `.prg`, or the programs in a `.t64` archive in directory order. T64 uses the same
[record support and legacy length repair as the PET](Pet.md#the-machine). PRG and T64 are made into the tape SAVE
writes; they can be saved as TAP or WAV, not back to the original archive.

**Cartridges.** MAME's chip files, named for their address (`.20`, `.40`, `.60`, `.70`, `.a0`, `.b0`), a `.prg` at its
address, and VICE `.crt` images. Any other file is a `.prg` when its first two bytes are a block's start or middle and
the rest is whole 1K pages, and otherwise a chip at `$A000`. A chip that fills a whole power-of-two part of its block
repeats through the block, and a cartridge whose ROM at `$A004` reads `A0CBM` starts at power-on. Any RAM a cartridge
brings is added; it is volatile and is not saved back. Start Machine offers `.b0` for a chip at `$B000`, as well as
the other chip extensions. Cartridges are launch inputs here; live hot-swap is not implemented.

**Drives.** 1541s and 1540s on the serial bus as devices 8 to 11, each with its own 6502, 2K of RAM, two VIAs and the
gate array that reads and writes GCR, running its own DOS, from [the ROM library](Roms.md), or with one of the older [ROM options](#roms) from MAME's `c1541` or `c1540` set, or without them from the
SDK's build of the same chips (`Serial/Dos1541.asm`, 901229-06 for a 1541 and 325303-01 for a 1540). Disks are D64 and
G64 images, which save back, or [NIB and NBZ](DiskImages.md#1541-nib-and-nbz-images) and [flux captures](DiskImages.md#flux-captures), which save as those; DOS 1's D67 is for the PET's IEEE-488 drives, not these serial drives. The reset line
resets them with the computer. `LOAD` from either can [Skip](Devices.md#media-speed) the file's transfer.

## ROMs

The VIC-20's ROMs, and its 1541s' and 1540s', come from [the ROM library](Roms.md), unless the launch's `roms` is `auto`,
`sdk` or `dumps` or it has a `romDirectory`. They are the chips below, with the kernal for the machine's television
standard, or others that `roms` chooses, and come from your own places or the SDK's build. With a `driveRomDirectory`,
the drives take their ROMs from it instead.

| Source | Chip |
| --- | --- |
| [`Vic20/Basic.asm`](../src/Retrocore.Machines.Commodore/Roms/Vic20/Basic.asm) | BASIC 2, 901486-01, and BASIC's part of the kernal's chip, `$E000-$E47B`, over the shared Commodore and Microsoft modules the PET's BASICs use. |
| [`Vic20/Kernal.asm`](../src/Retrocore.Machines.Commodore/Roms/Vic20/Kernal.asm) | The kernal from `$E47C`: 901486-06, and with `PAL = 1` 901486-07. |
| [`Vic20/CharacterGenerator.asm`](../src/Retrocore.Machines.Commodore/Roms/Vic20/CharacterGenerator.asm) | 901460-03, over the PET's character source. |
| [`Serial/Dos1541.asm`](../src/Retrocore.Machines.Commodore/Roms/Serial/Dos1541.asm) | The drives' DOS, 325302-01 with, by `REVISION`, the 1541's 901229-01, -02, -03, -05 or -06 (1, 2, 3, 5, 6), or the 1540's 325303-01 (40). |

`Vic20RomSourceTests` and `Dos1541SourceTests` pin each build by its SHA-256 and compare it with MAME's dumps when they
are present, which they match byte for byte. [The conversion log](conversions/Vic20.md) and [the kernal's rename
table](conversions/Vic20KernalRenames.md) record how the computer's sources were written, and
[Dos1541.md](conversions/Dos1541.md) and [its rename table](conversions/Dos1541Renames.md) the DOS's.

With one of those `roms` or a `romDirectory`, dumps from the `romDirectory` or `RETROCORE_VIC20_ROMS`, MAME's `vic20` and
`vic20p` chips, in the folder or its folder for the set, replace the sources' builds, and without either, those in the
cache's `vic20-roms/extract` folder when they load. `roms` chooses: `auto`, `sdk` to build from the sources whatever
dumps there are, or `dumps` to refuse the launch without them.

## Debugging

The VIC-20 is in the Run and Debug dropdown, and **Retrocore: Start Machine…** starts it with a program, a BASIC
file, a cartridge, a disk (in a 1541 as device 8) or a tape. Launch configurations take `"machine": "vic20"`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "VIC-20: hello",
    "machine": "vic20",
    "ramExpansion": "8k",
    "source": "${workspaceFolder}/hello.asm",
    "stopOnEntry": true
}
```

The ROMs run for `bootSeconds` (four seconds by default when something loads, as the RAM test takes over two with 32K)
to `READY.` before the program loads, at `$1400` by default, so the kernal's routines are ready for `JSR $FFD2`. A
`.prg` file loads as the kernal's LOAD does: one at BASIC's start on some VIC-20 (`$0401`, `$1001` or `$1201`) is a
BASIC program, which moves to this machine's start, is linked again there, has its pointers set and is started by RUN
(`run` false leaves it); any other is machine code, which starts at its first byte or `entryAddress`.

The options are:

- `video`: `ntsc` (the default) or `pal`;
- `ramExpansion`: `none` (the default), `3k`, `8k`, `16k`, `24k` (blocks 1 to 3) or `32k` (the 3K and blocks 1 to 3);
- `cartridge`: a file, or a list of a cartridge's chip files;
- `controllerType`: `joystick` (the default), or `koalaPad` for a [KoalaPad](KoalaPad.md) in the control port, which the
  pointer over the picture touches;
- `sound`: `speaker` (the default) or `off`;
- `cassette`: a `.tap`, `.wav`, `.prg` or `.t64` tape, put in with PLAY down; and `fastCassette` (on by default), which runs as
  fast as it can while the tape moves;
- `diskUnits`: the device numbers of drives on the serial bus, 8 to 11, such as `[8]`; `diskModel`: `1541` (the
  default) or `1540`; `disks`: `.d64`, `.g64`, `.nib` or `.nbz` images or flux captures for those drives in `diskUnits`' order (without
  `diskUnits`, as many drives as they need, from 8); and `driveRomDirectory`, a folder with the drives' ROMs, MAME's sets, in
  place of the library's;
- `printer`: `mps801`, `mps802` or `mps803` on the serial bus, with `printerSpeed`, `printerLayout`, `printerFonts`, `printerPaper` and `printerUnit`
  ([Printers.md](Printers.md));
- `userPort`: `none` (the default), or `rs232` for an [RS-232 interface](C64.md#debugging), whose other end runs at `serialBaud`. The VIC-20
  sends on VIA 1's CB2 and receives on its PB0 and CB1;
- `sdkRoms`: the folder of the ROM sources, such as the repository's, so breakpoints set there bind;
- `screen`: `color` (the default), `tv` on NTSC (a color television), `white`, `green` or `amber`;
- `speed`: `1` (the default) runs at the machine's clock, `2`, `4` or `8` that many times as fast, and `"max"` as fast
  as possible.

The panel's key bar has **Run/Stop** (Esc), **Restore**, **Stop+Restore**, **Clr**, **Home**, **C= Shift**, **f1** to
**f8**, and **Reset** (Ctrl+F12 or Ctrl+Break). Home is HOME, the arrows the cursor keys, Backspace DEL and Insert INST;
in the Desktop, F1 to F8 are f1 to f8. The VIC-20 has no reset key; Reset pulls the expansion port's reset line,
resetting the 6502, the VIAs, the drives and the printer and keeping RAM, and **Machine reset** stops at the kernal's first
instruction after it, where a cartridge that signs itself starts. **BRK** stops at a BRK, which the kernal takes to its
warm start. The debug host's key codes for the keys that type nothing are 256 (RESTORE), 257 (RUN/STOP and RESTORE)
and 258 (SHIFT and the Commodore key), each held for a tenth of a second.

The Drives view shows the Datasette with its keys, and each drive; `retro/media` takes the same requests by `device`
`cassette` or `disk8` to `disk11`. In the Machine view, **Add Card…** on a free **Device 8** to **Device 11** row
connects a 1541 or a 1540 there.

BASIC and the kernal each debug against their source when the machine runs that source's build for its video
standard, dumps included. BASIC's source covers its end in the kernal's chip. Without a source, each debugs against a
listing made from the ROM and its [symbol file](C64.md#roms-with-symbols-and-no-source).

**BASIC programs.** VIC-20 BASIC programs have the BASIC thread, the program document and `basic` launches, as the PET's
do; the [extension guide](VSCode.md#basic-programs) describes them. The dialect is `cbmbasic` (files
named `*.cbmbasic.bas`, or with `REM retrocore cbmbasic`; `petbasic`, its old name, still works), read and written on
the machine with the VIC-20's BASIC 2: the PET's BASIC 2 with its page-zero pointers three bytes higher, from `TXTTAB`
at `$2B`, and its program wherever the expansion puts it. The BASIC thread follows NEWSTT and GONE, with every page-zero
address from the running BASIC's assembly. An error's message comes from BASIC's table of addresses, entry X for error
X, which the kernal's errors 1 to 9 share.

## Testing

| Test | Checks |
| --- | --- |
| `Vic6560Tests` | The VIC's registers and what it reads, on blank ROMs: the light pen reads 0, the VIC sees colour RAM, and the window takes its rows each frame and its columns each line. |
| `Vic20MachineTests` | The machine on the dumps: `READY.` from power-on, the kernal's screen and colours, a typed program, `POKE 36869` choosing the character set, RUN/STOP and RESTORE, the joystick, and a voice's tone. |
| `Vic20OracleTests` (Conformance) | The ROMs against MAME's `vic20` and `vic20p` from power-on, instruction by instruction, booting BASIC and cartridges. |
| `Vic20TapeTests` | The Datasette through the kernal's own tape routines, and the TAP images it writes at its clocks. |
| `Vic20CartridgeTests` | The cartridge images, and a sample of MAME's `vic1001_cart` list starting on the RAM they were sold for. |
| `Dos1541SourceTests` | The 1541's and 1540's DOS from its source: each build's digest, its old names, its own code, and a VIC-20 that formats, saves and loads through each build with no dumps. |
| `Vic20DiskTests` | A 1541 or 1540 on the serial bus through the kernal's and the drive's own DOS. |
| `CommodorePrintingTests` | What its BASIC prints and lists on a printer on the serial bus, and the 64's and the 128's. |
| `SerialDiskSkipTests` | [Skip](Devices.md#media-speed) for LOAD from a 1541 or 1540, on the C64 and the VIC-20, and from a 4040 on the PET: what it leaves against a real load's, what runs the drive instead, and the debugger's stops around it. |
| `Vic20DiskOracleTests` (Conformance) | The 1541's and 1540's DOS against MAME's `c1541` and `c1540`. |
| `UserPortRs232Tests` | BASIC's device 2 through the RS-232 interface, and the 64's and the 128's. |
| `Cbm1541GateArrayTests` | The 1541's gate array on its own, with no disk and no ROMs. |
| `Vic20RomSourceTests` | Every chip's source by digest and against the dumps, the kernal's citations, and the machine booting from the SDK's builds on both standards. `BuildLinkTests` checks the BASIC and kernal builds' links, and the DOS's (`Dos1541LinksOnlyWhatItsBuildAssembles`). |
| `Vic20RomLibraryTests` | The VIC-20's, 1540's and 1541's ROMs from the ROM library: the sets for NTSC and PAL, a missing ROM, and a live kernal debugged in its source. |
| `Vic20DebugTargetTests` | The debug target on the ROM library's ROMs: its launch options, the keys that type nothing, its BASIC's pointers, its errors and screen, and the Machine view. |
| [`tools/Test-Vic20BasicDap.mjs`](../tools/Test-Vic20BasicDap.mjs) | A BASIC file on the BASIC thread unexpanded on NTSC and PAL, and with 3K, 8K and 32K on NTSC: stopping on entry, stepping, a GOSUB's frame, variables and the FOR loop, the program as text, an error, Step Into on SYS, and one hit for each statement though an interrupt returns to GONE. |
| [`tools/Test-Vic20Dap.mjs`](../tools/Test-Vic20Dap.mjs) | The debugger end to end: BASIC from the sources, breakpoints in BASIC's and the kernal's sources with the call stack, the colour picture, the reset stop, RUN/STOP and RESTORE, a program recorded on tape and saved as TAP, loaded back, a `.prg` on two expansions and a source launched, the free bytes unexpanded and with 3K, 8K and 32K, and PAL. A blank disk on device 8 formatted, a program saved, the disk saved as D64 and listed, and a second drive added and removed, with MAME's `c1541` set when it is there and the SDK's build of the DOS when it is not. |

The ROM-source builds, the debug target's tests and the DAP scripts need nothing external. The machine, cartridge,
tape and disk tests run on MAME's sets when they are there and otherwise on the SDK's builds of the same chips, the
1541's and 1540's included. The other tests are inconclusive without their fixtures. `<root>` is `RETROCORE_CACHE`, or `%USERPROFILE%\Retrocore`:

- MAME 0.264's `vic20`, `vic20p`, `c1540` and `c1541` sets, from the
  [MAME ROM sets on archive.org](https://archive.org/download/mame-0.264-roms-non-merged/): unzipped, each in its
  folder, in `RETROCORE_VIC20_ROMS` or `<root>\vic20-roms\extract`, and zipped in a `mame` folder beside that folder,
  in its parent. The DAP script reads the `c1541` set from `RETROCORE_VIC20_ROMS` or
  `%USERPROFILE%\Retrocore\vic20-roms\extract`, whatever `RETROCORE_CACHE` says.
- MAME 0.202's `vic1001_cart`, `vic1001_cass` and `vic1001_flop` software lists, each list's zips in
  `<root>\Test Media\vic20-media\extract\<list>\<list>`, and MAME's `vic1001_cart.xml` in `<root>\mame\hash`.
- For the comparisons, a MAME in `RETROCORE_MAME` (or `<root>\mame\mame.exe`); the cartridge comparison reads the
  `hash` folder beside it. They have been run with MAME 0.264.
