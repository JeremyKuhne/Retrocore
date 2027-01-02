# The Apple III

Retrocore emulates the Apple III of 1980, and [its Plus](#the-apple-iii-plus) of 1983: banked memory and extended
addressing, video modes, built-in and external drives, keyboard and sound. It boots Apple's SOS 1.3 disks: the System
Utilities, Business BASIC and the rest. The boot ROM's documented SDK source assembles byte-identically to Apple's chip,
so stepping into the boot ROM debugs at its source whether built from the SDK or loaded from a matching dump.

## Starting one

Pick **Apple III** or **Apple III Plus** in the Run and Debug dropdown, or use **Retrocore: Start Machine**. A launch
configuration names it with `"machine": "apple3"`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Apple III",
    "machine": "apple3",
    "disks": ["${workspaceFolder}/disks/SOS-Utilities.dsk"]
}
```

| Option | Meaning |
| --- | --- |
| `model` | `iii` (the default) or `iiiplus`, the [Apple III Plus](#the-apple-iii-plus). |
| `interlace` | The Apple III Plus's interlace switch, `false` by default. |
| `ramKilobytes` | 128, 256 (the default) or 512 (third-party upgrades). |
| `disks` | Images for .D1, the built-in drive, then the external .D2-.D4: DOS-order (`.dsk`, `.do`), ProDOS-order (`.po`), WOZ or `.nib`, or [flux captures](DiskImages.md#flux-captures). Disks load with their images' locks ([the default lock](Devices.md#the-default-lock)); the machine writes an unlocked one in memory, and **Save** saves it. |
| `roms` | `auto` (the default): MAME's `apple3` set when it is found, else the SDK's build of the same chip; `sdk` builds from the sources whatever dumps there are; `dumps` refuses the launch without them. A dump that differs from the build only at `$FFC0-$FFEF`, as MAME's archived sets do, runs with the ROM's symbols in place of `BootRom.asm`'s source, and one that differs elsewhere with neither; the Machine view's ROM row says that it differs. |
| `romDirectory` | MAME's `apple3` set (`apple3.rom`, and `341-0028-a.rom` where it is there), else `RETROCORE_APPLE3_ROMS`, else the cache's `apple3-roms/mame/apple3` when the set loads from it. Without it the ROM comes from the SDK, and the Machine view's ROM row says so. |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed). Fast is the default; Skip takes the waits out of the 5.25-inch drives' transfers. The older `fastDisk` boolean is still accepted. |
| `sound` | `speaker` (the default) or `off`. |
| `screen` | The monitor: `composite` (the default), `color` or `tv`, or a monochrome `white`, `green` or `amber` one ([below](#apple-ii-emulation)). The display panel's **Screen** changes it. |
| `proFiles` | ProFile cards, each `{ "slot": 4, "image": "profile.po" }` with slot 1-4 and an optional image ([The ProFile](#the-profile)). |
| `controllers` | [Game controllers](#game-controllers) on the joystick ports (`true` by default), or `false` for none. |
| `softCard3` | Microsoft's SoftCard /// in this slot, 1-4, for CP/M ([The SoftCard ///](#the-softcard-)). |

[`retrocore media`](DiskImages.md) and the desktop app's image explorer list, copy and change the files on SOS disk and ProFile images, and
make directories on them; [Business BASIC programs](BusinessBasic.md#programs) go on as SOS files.

With no disk, the boot ROM runs its diagnostics and shows RETRY. Press a key to try again once a disk is in.

## The Apple III Plus

The Apple III Plus (`"model": "iiiplus"`), which Apple shipped from December 1983, is an Apple III with 256 KB, a
clock, a new keyboard and video that can be interlaced. Its other ROMs are the III's, so SOS and every program run as on
a III, whose emulation already has the clock.

- **Interlaced video.** A switch on the back interlaces the picture: `interlace` in the launch configuration, or the
  **Video** row's **Interlace** in the **Machine** view, which changes it while the machine runs. The picture has 384
  rows, two for each line. With the switch off, both show the line. With it on, page 1 fills the space between the
  lines, so text and graphics on page 1 look the same here, where neither has gaps; and when a program shows page 2, its
  lines alternate with page 1's below them, for 560 by 384 dots: "merge pages 1 and 2 of screen memory", as Apple's
  letter to developers has it. A program that draws on one page while it shows the other wants the switch off. Apple II
  emulation's modes show the chosen page on both rows.
- **Keyboard.** It has the Apple IIe's keys and a numeric pad, with a Delete key the III lacks. Here Delete sends `$7F`,
  as the IIe's does, on either machine: none of our documents gives the Plus's code. On the III's own keyboard
  CONTROL-backslash sends it (Service Reference Manual, 8.6).

## Apple II emulation

Apple's Apple II Emulation disk turns the machine into a 48K, 1 MHz Apple II Plus. Boot it, then, at its menu, put
an Apple II disk such as DOS 3.3 in the built-in drive (the **Drives** view's drive 1) and press RETURN.

- The disk loads the II Plus's ROMs into write-protected RAM at `$D000-$FFFF`, then clears VIA 1 port A bit 6, the
  mode trap. That hides the VIAs, so nothing can change the environment register again: only turning the machine
  off leaves the mode. The **Machine** view's environment register says "Apple II mode".
- The screen has the Apple II's modes: 40-column text, lo-res and hi-res, with or without four rows of text, on two
  pages. Text is white, and hi-res shows the Apple II's colors in the III's palette.
- **Color composite**, the default, shows filled hi-res areas in solid colors. **Color** leaves them as stripes of
  colored dots. **Color TV** is softer, with colored fringes on hi-res and on mixed mode's text. The Service Reference
  Manual's video PROM (6.29) stops the color burst for a full screen of text, which stays white.
- The III's own modes look the same on the first two, and softer on **Color TV**, but for its black and white text and
  graphics, which have no burst. How much softer hasn't been checked against a real set.
- A monochrome monitor shows each color as a gray in the order of the colors' numbers, as the black and white output's
  resistors make them (6.27), and each hi-res dot as a sharp white one.
- The III's RGB output shows emulation's hi-res in black and white only (the SOS Device Driver
  Writer's Guide). No choice stands for that one.
- CONTROL-RESET is an NMI there, which the emulation's ROM points at the Apple II's reset code, as RESET is on a
  II Plus.
- The first [game controller](#game-controllers) is the Apple II's joystick, and ESCAPE at the menu opens the
  configuration menu. The arrow keys pick Integer BASIC, a serial or a communications card for the III's serial port
  (`PR#5` or `PR#7`, and `IN#`), its rate and the rest there; RETURN boots with them, and Closed Apple-RETURN saves
  them to the Emulation disk.
- The machine is still an Apple III underneath: the debugger shows its banks and its registers, and the panel's
  keys and sound work as before.

## Game controllers

Game controllers drive the two joystick ports. SDL reads Xbox, PlayStation, Switch Pro and most other controllers, even
with VS Code in the background, and the **Machine** view's **Joystick ports** row lists them; the launch option
`controllers: false` turns this off.

| | Joystick 0 (port B), the first controller | Joystick 1 (port A), the second |
| --- | --- | --- |
| Left stick or d-pad | `PDL(0)` and `PDL(1)` in Business BASIC | `PDL(2)` and `PDL(3)` |
| A (Cross) | the pushbutton, `BUTTON(0)` | `BUTTON(2)` |
| B (Circle) | the switch, `BUTTON(1)`, on while held | `BUTTON(3)` |
| In Apple II emulation | paddles 0 and 1, buttons 0 (A) and 1 (B) | paddles 2 and 3, button 2 (A) |

Apple's Emulator reads port A's stick as paddles 0 and 2 and port B's as 1 and 3, so an Apple III joystick is no Apple
II joystick there. In emulation the controllers are wired for the Apple II's paddles instead. A joystick with no
controller is centered.

## The hardware

- **Processor.** A 6502A at 2 MHz, which drops to 1 MHz while the beam draws a visible line with video on, or
  always when the environment register asks. The Service Reference Manual gives 1.4 MHz on average. Since the
  speed changes, the emulator paces the III, and the debugger counts its time and runs its deadlines, by the
  14.318 MHz master clock, in ticks of the slots' 1.02 MHz (14.318 MHz / 14), the clock the VIAs and the sound
  run at. Cycle counts, cycle budgets and breakpoints stay in the 6502's own cycles.
- **Memory.** 32K banks. The last is the system bank, at `$0000-$1FFF` and `$A000-$FFFF`; the bank register
  (`$FFEF`) picks the one at `$2000-$9FFF`. Bank number 7 (15 with 512K) is bank 0, with the system RAM, as the
  memory board decodes it.
- **Registers in the VIAs.** The environment register (`$FFDF`) sets the speed, I/O, video, reset, write protection,
  the stack and the ROM. The zero-page register (`$FFD0`) moves zero page, and the stack with it.
- **Extended addressing.** With zero page in `$18xx-$1Fxx`, `(zp),Y` and `(zp,X)` read an X-byte at the pointer XOR
  `$0C00`. With bit 7 set, it reaches bank N below `$8000` and N+1 above. SOS keeps its buffers in banks this way.
- **Video.**
  - 40-column text, black and white or in 16 colors.
  - 80-column text.
  - 280×192 black and white, or with a color byte per 7 dots.
  - 560×192 black and white, and 140×192 in 16 colors.
  - Smooth scrolling.
  - A 128-character set in RAM, loaded through the screen holes.
- **Disks.** The Disk II's logic, built in, with three external drives.
- **Other devices.** The keyboard with its Apple keys, the speaker and the 6-bit DAC, the clock and the serial port.
- **Slots.** Four, for ProFile interface cards ([The ProFile](#the-profile)) and the SoftCard /// ([The SoftCard
  ///](#the-softcard-)).

## The ProFile

Apple's ProFile is a 5 MB hard disk, cabled to a ProFile interface card in one of the four slots. SOS reaches it through
the `.PROFILE` driver in `SOS.DRIVER`; the System Utilities disk's copy is configured for slot 4, so a card there (the
launch's `proFiles`, or **Add Card** in the Machine view) with an image in its ProFile works once SOS boots
from the floppy. The boot ROM cannot boot from it. The image is a ProDOS-order (`.po`, `.hdv` or `.chd`) image of a SOS
volume, up to 65535 blocks, of which `.PROFILE` as Apple shipped it uses the first 9728; the machine can write to it, and
changes stay in memory.

The card follows Apple's driver ([Sos.md](Sos.md)):

- **Ports** at `$C080` plus 16 times the slot: `+0` writes a byte to the ProFile, `+1` reads one, `+2` is the status
  (bit 7 set while BSY is low, bit 6 a parity error, bit 0 no ProFile), and a write to `+3` clears the parity error.
- **Lines** are an addressable latch that any access to the card's `$Cn00` page sets: address bits 0, 1 and 3 pick
  the line (CMD, the direction, the interrupt enable, the port's read/write line and the ProFile's reset) and bit 2 is
  its level. So `$Cn04` raises CMD, `$Cn00` drops it, `$Cn0C` resets the ProFile.
- **Pseudo-DMA** moves whole pages. The driver points the zero-page register at the buffer and calls the boot ROM's
  chain of `SBC #$01`/`BEQ` at `$F800`. As the Service Reference Manual describes, each fetch from `$F800-$F8FF` lowers
  DMA OK, and the card moves one byte between the ProFile and RAM at the zero page's page and the fetch's low byte,
  while the CPU still reads the ROM. Every fetch counts, the dummy reads of the last, taken branch among them, which is
  why the driver enters the chain at even addresses and keeps bytes 0 and `$FE` of a short last page aside. The card
  that answers is the last one the CPU reached.
- **The ProFile** (`ProFileDrive`, shared with the [Apple II's card](Apple2.md#slots-and-cards)) plays the Z8
  controller's side of the CMD-BSY handshakes: response 1 for a command, 2 when a read's status and block are ready,
  3 or 4 for a write's data and 6 to write it. It answers at once, keeps no tags, and gives its identification
  block at `$FFFFFF`. The card's interrupt is not raised; the driver turns it off.

`Apple3ProFileTests` runs Apple's `.PROFILE` 1.30, assembled from the SDK's source, against the card, reading and
writing buffers at every alignment. Under SOS itself, `Apple3SosTests` boots the System Utilities with a card in slot 4:
they format the ProFile as `/HARD`, copy `SOS.KERNEL` onto it, whose bytes match the floppy's, and list it, and a second
boot lists the volume again from the ProFile.

Apple III Pascal's disks have no `.PROFILE`. To compile a source of several files from a ProFile
([Pascal](Pascal.md#rebuilding-a-linked-program)), the emulator puts the SDK's `.PROFILE` in /PASCAL1's `SOS.DRIVER`
instead of `.SILENTYPE`, in memory only, and a card in slot 4; Apple III Pascal 1.0, 1.1 and 1.2 all boot with it.

## The SoftCard ///

Microsoft's SoftCard /// (1982) puts a Z80 on a slot card so the Apple III runs CP/M. The Z80 has no memory of its
own: it borrows the Apple III's bus by DMA, and the 6502 stops while it runs. The launch's `softCard3` puts it in a slot,
1 to 4, as **Add Card** in the Machine view does, and its CP/M Master disk boots from `disks` to "Apple SoftCard /// CP/M
56K Version 2.20" and `A>`.

The card follows MAME's `softcard3`, which its authors describe as a best guess from the boot disk and checks on real
hardware, and the installation manual
([archive.org](https://archive.org/details/apple-iii-soft-card-iii-installation-and-operation-manual)):

| Part | What it does |
| --- | --- |
| Clock | Twice the slots' 1.02 MHz. The boot code puts the III in 1 MHz mode before switching, so an Apple cycle holds two Z80 T-states, now and then three. |
| Mapping PROM | 256 bytes: the Apple address is the Z80's low byte plus the PROM entry for its high byte, times 256. The DMA goes into the 6502's view, so it follows the bank and zero-page registers. Z80 `$0000` is Apple `$2000`, the I/O page is at Z80 `$A000` and zero page at `$F000`. The SDK's [`SoftCard3Prom.asm`](../src/Retrocore.Machines.Apple3/Roms/SoftCard3Prom.asm), byte-identical to MAME's `softcard3.rom`, is the card's PROM. |
| Registers | At `$C080 + slot * 16`. A read returns `$50`, which the boot code looks for. Writing `$01` arms a Z80 reset for the next switch; writing `$10` lets the card answer reads of `$FFFC` and `$FFFD`. |
| Switching | A 6502 read of `$FFFC` hands the bus to the Z80 and starts a supervision timer; a read of `$FFFD` stops the timer. The Z80 hands the bus back with `OUT ($00),A`. If the timer fires first, the card hands it back anyway, so the 6502 can serve SOS. MAME's period, 5 Hz, is marked as unchecked. |
| Boot | Its own boot blocks, not SOS's. They load at `$A000`, look for the card from slot 4 down, load the SOS drivers named in `DRIVER.SOS`, and run CP/M's console, printer and disk I/O through those drivers on the 6502. |

No source says whether the card lets the waiting 6502 make a refresh read in each Z80 opcode fetch, as the Apple II's
SoftCard does, so it makes none; the Apple III's own video refreshes its RAM. Interrupts are not modelled, as MAME has
none.

The Z80 debugs as its own thread, **SoftCard /// Z80**, beside the 6502's: source breakpoints, stepping by line, the
call stack, its registers and cycle counts. A Z80 line's count, and a `CALL` or `RST` line's latest call, are in the
Z80's T-states, which stop while the 6502 has the bus; a 6502 `JSR` line's call and the machine's total are in the
III's cycles. As on the Apple II, the instruction the Z80 goes on with when the 6502 gives it the bus back, which the
supervision timer can make any instruction, is at a boundary: a breakpoint there stops, and its line, a call made
there and a call returning there count. `z80:` names memory as the Z80 sees
it, through the PROM, so `z80:$0100` is the Apple's `$2100` in the bank switched in, and a data breakpoint there
watches the Z80's own accesses. A `.cpu Z80` source loads at `z80:$0100` and starts there with the Z80 holding the
bus; the supervision timer does not run, so it keeps the bus until its `OUT ($00),A`. An instruction breakpoint at
`z80:0x0000` stops CP/M's boot at the Z80's first instruction.

## Debugging

The Apple III debugs as the Apple II does: source breakpoints, the call stack, stepping and memory views. The boot ROM's
source, [`BootRom.asm`](../src/Retrocore.Machines.Apple3/Roms/BootRom.asm), is a ROM module, so a breakpoint in it stops
there. Its hardware names are in [`Apple3Equates.asm`](../src/Retrocore.Machines.Apple3/Roms/Apple3Equates.asm), and SOS's entry points for drivers in
[`SosEntries.asm`](../src/Retrocore.Machines.Apple3/Roms/Sos/SosEntries.asm).

The boot ROM also has a symbol file, [`BootRom.Apple3.asm`](../src/Retrocore.Machines.Apple3/Roms/Symbols/BootRom.Apple3.asm),
which the debugger and the editor use when the source isn't there, and the debugger also for a dump that differs from
the source only in the copyright notice at `$FFC0-$FFEF`, as MAME's archived sets do.
[The Apple II's guide](Apple2.md#roms-with-symbols-and-no-source) says how symbol files work and where a source of your
own goes: here it is `BootRom.asm` in `Sdk\Roms\Apple3` in Retrocore's data folder. `Apple3Equates.asm` stays, as the symbol
file includes it. `Retrocore.Debug --symbols apple3 <folder>` makes the file again after a change to the source. SOS, its
drivers and Business BASIC come from disks and have no symbol files.

Memory references can name a bank:

- `system:$A000` reads the system bank, and `bank2:$2000` bank 2, whichever is switched in;
- `rom:$F000` reads the boot ROM, even when RAM is mapped over it;
- `x81:$3000` reads through X-byte `$81`, as SOS writes an extended address.

A breakpoint on `bank2:$2000` stops only while bank 2 is switched in. A data breakpoint there stops for each access that
reaches that byte, through the bank register or an X-byte. **Retrocore: Open Memory** lists the banks.

A program calls SOS with `BRK`, a call number and its parameters' address:

- A function breakpoint such as `sos OPEN`, or `sos` for every call, stops before the call. With a log message
  such as `{sos} from {PC}` it traces calls instead, writing lines such as `OPEN ".CONSOLE" from $866D`.
- **BRK instructions** (on by default) stops only at a `BRK` that is not a call, such as `BRK $00` from running
  into empty memory, and at SOS's debug call, `BRK $FE`.

[Breakpoints.md](Breakpoints.md#sos-call-breakpoints) has the details.

A [scanline breakpoint](Breakpoints.md#scanline-breakpoints) stops as the video beam reaches a line and column: columns
0-39 are a line's visible part, and `192:0` is where vertical blanking starts. The call stack follows calls through routines that switch banks. A caller in a bank switched out since keeps its address,
but its name and source line come from what the address reads now.

Apple III Pascal's programs debug on a Pascal thread, by source line through the compiler's listing: see
[Pascal.md](Pascal.md).

SOS itself debugs at its source: the SDK has the kernels of SOS 1.3, 1.1 and 1.0, their bootstrap loader and
drivers, each byte-identical to the disks', and the debugger maps the drivers as SOS loads them. [Sos.md](Sos.md)
covers them.

The SDK also has the source of Business BASIC's interpreter, byte-identical to the `SOS.INTERP` of the 1.23, 1.0, 1.1,
1.2 and 1.3 disks, and debugs at that source where SOS loads it. Programs in Business BASIC debug on a BASIC thread,
statement by statement. [BusinessBasic.md](BusinessBasic.md) covers both.

The display panel shows the screen, with **Disk speed**, **Sound** and its volume, and buttons for Ctrl, CONTROL-C,
CONTROL-RESET, Esc and the Apple keys. Left Alt is Open Apple, right Alt Solid Apple, and Ctrl+F12 CONTROL-RESET.

## Against MAME and the manual

The machine was checked against MAME's `apple3` driver and Apple's Service Reference Manual (1982), and follows the
manual where they differ.

- **Power-on.** `Apple3OracleTests` matches MAME's instruction trace, registers included, from power-on to the
  boot ROM's first disk access, through every diagnostic, except for the screen-blank bit the ROM reads at `$F60F`
  and then masks off, which the test leaves out. What the hardware leaves to chance follows MAME so the two
  run in step: RAM powers on as `$FF`, the beam starts at line 192, and the test takes MAME's power-on X, S and P.
  The comparison stops at the drive check, where MAME's empty drive returns nothing and ours reads noise, as a real
  drive does, so ours reaches RETRY a little later. MAME's tracer is unsafe here: a debugger read of zero page
  latches an X-byte in its driver, so the oracle script (`tools\Apple3Oracle.lua`) traces registers only.
- **Timing.** A line is 65 states of 1 MHz, 25 of them horizontal blanking, one stretched by 2 dots: 912 dots (MAME
  uses 910). A frame is 262 lines, 70 of them vertical blanking, and one more on the Apple III Plus. The 2 MHz clock is
  MAME's measured 1.905 MHz, a little above the manual's 1.8 MHz maximum.
- **Banks.** The memory board's decode equations (the 128K board's RAS and CAS PROMs) make bank number 7, 15 with
  512K, bank 0 with the system RAM, from the bank register or an X-byte; MAME gives that view to X-byte `$8F` only,
  and SOS's `CNVRT.ADR` relies on it. An extended access to the last bank wraps its partner to bank 0. What 128K
  does with values 3-6 depends on which RAS PROM pairs with which board, which the manual does not say; here they
  wrap to banks 0-2. The X-byte's bank is four bits, as in MAME, for 512K; Apple's board has three lines.
- **Video.** Every mode matches MAME pixel for pixel on a made-up screen, but for the differences below, and so do the
  RETRY screen (but for its cursor), SOS's System Utilities (but for their own characters, which MAME garbles),
  Business BASIC, the dealer diagnostics' menu and Apple II emulation's text. The mode bits follow the manual's truth
  table. Page 2 of 280-dot color is at `$6000`/`$8000`, where the video PROM, Apple's `.GRAFIX` driver and the dealer
  diagnostics have it, though the manual's text says otherwise. 80-column text is white, where MAME draws it green,
  and page 2 swaps its two halves, which MAME leaves out. Our own choices: 140-dot color uses the graphics palette
  (MAME, the text palette), flashing toggles every 16 frames, smooth scrolling moves hi-res modes only, as in MAME,
  and a frame keeps each line's switches but reads memory when drawn.
- **The Apple III Plus.** Its only new ROM is the sync ROM, 342-0145-A for the III's 342-0030. The manual's sheet of it
  (5.9) and the Interlace Kit's instructions, which fit the ROM and the switch to a III, give the wiring: the switch
  joins the ROM's field output to its field input, and to the FORCPAGE line of the video mode ROM, 342-0032. The dump
  of 342-0145-A holds the half with the field input low, which the switch leaves in use when it is off. There the
  vertical counter reloads at 248, not 250, and skips 508, for 263 lines, and the vertical sync starts half a line later
  than the III's. The field output goes high as vertical blanking starts, which selects the other half, not dumped: we
  take it to be the III's 262 lines and sync, since 263 and 262 make the 525 lines of an interlaced picture. The second
  field's vertical sync is then half a line nearer its picture, which puts its lines above the first's. 342-0032's
  contents show page 1 in the III's modes while FORCPAGE is low, in the first field, and the chosen page while it is
  high. MAME has no Apple III Plus.
- **Disks.** The disk sequencer steps with the CPU, two clocks to a 1 MHz cycle and one to a 2 MHz cycle; SOS
  writes at 1 MHz, and drift between the two clocks lost bits. While writing, a cell is exactly 8 sequencer
  clocks, on the Apple II too.
- **Keyboard.** A typed capital or shifted symbol holds SHIFT, since SOS makes lowercase itself, and queued keys
  come 20 ms apart, since SOS takes keys by interrupt.
- **Joysticks.** The Service Reference Manual's table (10.4) gives the A/D converter's inputs, and the Owner's Guide
  which paddles and buttons they are in emulation; MAME reads the second stick from inputs 4 and 5, not 3 and 4.
  No document gives the ramp's length, so it is what SOS and the Emulator's PREAD both take it to be. The
  manual gives at least 500 microseconds for the charge before the ramp (10.5), as SOS does, and only 40 in its
  joystick section. Which way the vertical input runs is MAME's: up is 255 in SOS.
- **Apple II mode.** The environment is `$FC` there: 1 MHz, I/O, video, NMI, write protection, the primary stack and
  no ROM. The screen scrolls one line after CONTROL-RESET, as a II Plus's does. Its video follows the equations of the
  manual's video PROM (6.29) and is tested against Retrocore's Apple II, since MAME draws the III's native modes
  there.

  The Owner's Guide says CONTROL-RESET boots a disk there. The Service Reference Manual says it can't leave the mode
  (8.5), and the Emulation disk's ROM agrees: its NMI and reset vectors are the same, and nothing on the way
  looks at CONTROL.

## Testing

- `Apple3BusTests`, `Apple3VideoTests` and `Apple3PlusTests` need no files.
- `Apple3RomSourceTests` pins the boot ROM source by SHA-256.
- `Apple3MachineTests`, `Apple3SosTests` and `Apple3EmulationTests` run on MAME's `apple3` set
  (`RETROCORE_APPLE3_ROMS`, by default `<cache>\apple3-roms\mame\apple3`) when it is there and otherwise on the SDK's
  build of the boot ROM and the Disk II's sequencer, as Apple III sessions do (the debug host looks in the same folder;
  `roms` chooses). Apple's SOS disks (`RETROCORE_APPLE3_DISKS`) and, for the emulation test, the DOS 3.3 System Master
  in `iie-disks` are [external files](Development.md#external-files); without them those tests report inconclusive.
- `Apple3OracleTests` runs MAME (`RETROCORE_MAME`). Every archived MAME set (to 0.279) has an older dump of the
  boot ROM (CRC `55e8eec9`), read from a running machine, so `$FFC0-$FFEF` holds RAM; the chip's contents (CRC
  `1af7ec42`) have the copyright string there, which the SDK's source builds.
- `Apple3ProFileTests` needs no files: it runs Apple's `.PROFILE` driver from the SDK on the SDK's boot ROM.
- `SoftCard3Tests` needs no files but for its CP/M boot, which needs the SoftCard /// CP/M Master disk
  (`RETROCORE_SOFTCARD3`, by default `softcard3` in [`Test Media`](Development.md#external-files)), and its
  PROM check, which needs MAME's `softcard3.rom` in that variable's `extract` folder, or `<cache>\softcard3\extract`. `SoftCard3OracleTests` runs MAME.
- `node tools/Test-Apple3Dap.mjs` drives the debug host, with scanline breakpoints, and breakpoints and calls across
  banks, and `node tools/Test-SoftCard3Dap.mjs` the SoftCard ///'s Z80 thread, booting CP/M too when the master disk is
  there.
