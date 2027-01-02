# Cycles and bus arbitration

Each machine steps its CPU and its other chips in its own order, and each has its own way of taking time from the
CPU: DMA that skips the CPU's cycle, a held RDY or WAIT line, or a clock that runs slower for some accesses. This page
puts them side by side, as the code does them, so a change to one machine's loop, a CPU core or a shared chip can be
checked against every machine that depends on it.

In the table, *one step* is what one call to the machine's `StepCycle` advances, and *order* is what runs in that
call, first to last. A chip that runs *before* the CPU in a cycle sees the bus as it was before the CPU's access; one
that runs *after* sees that access.

The order is what a program sees. Some machines defer a chip's work until something can tell, without changing it:
[Running devices on demand](OnDemandDevices.md) says how.

## The machines

| Machine | CPU and clock | One step | Order in a step | How the CPU loses or stretches cycles |
| --- | --- | --- | --- | --- |
| [Apple-1](Apple1.md) | 6502, 1.022727 MHz | One CPU cycle. | The CPU, then `Bus.Tick`: the terminal, keyboard, PIA and the ACI's cassette. | The RAM's refresh holds the 6502 four cycles of every 65, on which the devices run alone; the machine's clock counts them. The terminal's busy line is a PIA bit the Monitor polls; nothing asserts RDY. |
| [Apple II, II Plus, IIe](Apple2.md) | 6502 or 65C02, 1.020484 MHz | One CPU cycle. With a SoftCard running, `StepTState` advances half of one, a Z80 T-state. | IRQ sampled, then the start of the video's fetch for the cycle (`ScanCycle`), then the CPU, then `Bus.Tick`: the Disk II, the other cards, the Mockingboard, the mouse and audio. | None for the 6502 alone: nothing asserts RDY. A SoftCard that owns the bus holds the 6502 at its next instruction boundary by skipping its step, and the Z80 runs a T-state in each half of the cycle. While the 6502 runs, the card holds the Z80 with WAIT. The held 6502 reads its held address once in each of the Z80's opcode-fetch refreshes, with the read's side effects. |
| [Apple IIgs](AppleIIgs.md) | 65C816, 2.86 MHz, or 1.02 MHz at the slow speed | One CPU cycle, whose length varies: 5 periods of 14.31818 MHz fast, 10 with a refresh, and a whole Mega II cycle, 14 or 16, slow. | IRQ sampled, then the CPU, whose access moves the clock on, then the one-second signal and the keyboard's microcontroller. The clock starts each Mega II cycle it passes: the video's fetch, the speaker and the blanking interrupts, before the CPU's access in the same cycle. | Clock stretching: an access to the slow side waits for the next Mega II cycle and takes it whole, and every access does at the slow speed. Nothing asserts RDY. |
| [Apple III](Apple3.md) | 6502, 1 MHz or about 1.9 MHz | One CPU cycle, whose length varies: 14.031 dots slow, 7.516 fast. | IRQ sampled, the cycle's speed chosen, then the CPU, then the SoftCard ///'s T-states for that time, then the disk, NMI, `Bus.Advance` (the VIAs, paddles, keyboard and beep) and the line counter. The video takes a whole line at each line start. | Clock stretching: a cycle is slow while the environment register asks for 1 MHz, or while the beam is drawing with video on. A SoftCard /// that owns the bus skips the 6502's step at its next instruction boundary. Nothing asserts RDY. |
| [Atari 400, 800, XL and XE](Atari800.md) | 6502, 1.789773 MHz NTSC, 1.773447 MHz PAL | Machine cycles until the CPU has run one, so the DMA cycles before it are included. `Run(ulong)` counts machine cycles. | ANTIC's DMA for the cycle (`BeginCycle`), ANTIC's NMI, then, unless ANTIC took the cycle, IRQ, NMI and RDY set and the CPU stepped, then `Bus.Tick` (POKEY, SIO, cassette, audio, the 810s at 500 kHz; all but the drives on demand), then GTIA's rendering of the cycle and the beam (`EndCycle`). | DMA: a cycle ANTIC takes (missiles, the display list, players, playfield, refresh) skips the CPU's step outright. WSYNC: a write to it holds RDY from two machine cycles later until cycle 105 of the line. The held CPU repeats its read on each held cycle, and the bus does not stop a repeated read's side effects. |
| [Commodore 64](../src/Retrocore.Machines.Commodore/C64/C64Machine.cs) | 6510, 1.022727 MHz NTSC, 0.985248 MHz PAL | One CPU cycle, which is one VIC-II cycle. | The VIC-II's cycle (`TickVideo`), then IRQ and NMI set as the devices drove them a cycle before, and RDY, then the CPU, then `Bus.Tick`: both CIAs, the time-of-day clocks, the SID, the keyboard, the joysticks and RESTORE. A CPU write reaches the VIC-II from the next cycle. | RDY: on a bad line the VIC-II pulls BA low for cycles 12 to 54, and BA drives RDY. Writes go through, as the 6510 ignores RDY on them. While BA is low the bus reads without side effects (the RAM under the I/O area), so a repeated held read runs its side effects once, on the cycle that completes. AEC only decides what the VIC-II's fetches read. A sprite's DMA pulls BA low three cycles before its fetches, as a bad line does. |
| [BBC Micro](BbcMicro.md) | 6502, 2 MHz, with a 1 MHz bus | One CPU cycle, and one, two or three 2 MHz device ticks. | NMI and IRQ set, then the CPU, then `Bus.Tick`: the video, and on the 1 MHz phase the VIAs, light pen, keyboard and ADC, then the serial ULA, the 8271 and the sound chip. | Clock stretching: an access to the 1 MHz bus (FRED, JIM, and SHEILA's 6845, ACIA, serial ULA, VIAs and ADC) calls `Tick` from inside `Read` or `Write`, once or twice so the access ends on a 1 MHz cycle. The CPU's own cycle count does not grow. Nothing asserts RDY. |
| [Color Computer 1, 2, 3 and clones](Coco.md), [Dragon](Dragon.md) | 6809E or 6309E, 0.894886 MHz or 1.789773 MHz (a PAL Dragon 0.888625 MHz or 1.77725 MHz) | One CPU bus cycle. The devices then advance one or two time units, a unit being a fast cycle. | IRQ, FIRQ, NMI and HALT set, then the CPU, then `Bus.Tick`: the video (the VDG or the GIME), keyboard, cassette, cartridge, the disk controller and audio, then the PIA's inputs and the signals again. | Clock rate: the SAM's rate picks how many units a cycle takes. Rate 0 is slow, and the others are fast, except that on a CoCo 1 or 2 rate 1 is slow for RAM and PIA 0 (a dead cycle stays fast). A CoCo 3's GIME is slow only at rate 0. The VDG reads each line's 32 bytes through its own read and takes no CPU cycle. The disk controller's HALT stops the CPU between instructions, with the bus idle. |
| [Commodore PET](Pet.md) | 6502, 1 MHz | One CPU cycle. | IRQ set, then the CPU, then `Bus.Tick` (the VIA, keyboard, audio, cassettes, the PIAs' control lines and the video's line start), then each 4040 drive. | None. On the 2001's board, a CPU access to video RAM while the beam is drawing shows as snow on the screen; it does not delay the CPU. |
| [Ohio Scientific Model 400](Osi400.md) | 6502 or 6800, 1 MHz | One CPU cycle. | The CPU, then `Bus.Tick`: the ACIA, then the terminal. | With a 6800, the 74123 clock doubles phase 2 while A15 is high, so cycles above `$7FFF` take 1.5 µs; the machine's clock counts half microseconds. No wait input is used. The ACIA's IRQ is unconnected on the schematic, and the PIA's is taken to be unconnected too (`Osi400Bus`). |
| [VIC-20](Vic20.md) | 6502, 1.022727 MHz NTSC, 1.108405 MHz PAL | One CPU cycle. | IRQ and NMI set, then the CPU, then `Bus.Tick` (both VIAs, cassette, the VIC, keyboard), then the 1541s by their own clock and the serial bus's inputs. | None: the VIC fetches in the half of each cycle the CPU doesn't use. |
| [TRS-80 Model I](Trs80ModelI.md) | Z80, 1.77408 MHz | One T-state. | INT and NMI set, then the CPU, then `Bus.Tick`: video, keyboard, cassette, and with an Expansion Interface its 40 Hz clock and the FD1771. | None. WAIT is never asserted. With snow turned on, a video RAM access shows as snow, without a wait state. |
| [TRS-80 Model III, 4, 4P](Trs80Model3And2.md) | Z80, 2.02752 MHz, or a Model 4's 4.05504 MHz | One T-state. At 4 MHz the devices advance every other T-state. | INT, WAIT and NMI set, then the CPU, then `Bus.Tick`: video, keyboard, the reset latch, cassette, the frame interrupt, the FD1793 and its motor timeout. | WAIT: an `OUT $F4` with bit 6 set holds WAIT until the FD1793 raises DRQ or INTRQ. Port `$EC` bit 6 switches a Model 4 to 4 MHz. No video wait state. |
| [TRS-80 Model II](Trs80Model3And2.md) | Z80, 4 MHz | One T-state. | INT (from the daisy chain) and NMI set, the board's WAIT added, then the CPU, then the interrupt acknowledge and RETI, then `Bus.Tick`: the DMA, video, keyboard, the CTC, the FD1791 and the PIO. | Wait states: the board adds one to every M1 fetch, and to every memory access while the boot ROM is enabled. The DMA takes the bus with BUSREQ at the end of a machine cycle of the Z80's, which then stands still while the DMA reads and writes in cycles of its own. |
| [Kaypro II and 4](Kaypro.md) | Z80, 2.5 MHz | One T-state. | INT (from the daisy chain) and NMI set, then the CPU, then the interrupt acknowledge and RETI, then `Bus.Tick`: video, keyboard, the FD1793 and both PIOs. | None. WAIT isn't used: the FD1793 raises NMI while the Z80 is halted and the controller wants a byte or has finished, so HALT then INI moves each byte. |
| [TRS-80 Model 100](Trs80Model100.md) | 80C85, 2.4576 MHz | One 8085 state. While the machine is off, the devices still advance. | The CPU, then `Bus.Tick` (the 81C55, the clock chip, keyboard, audio), then the cassette, then RST 7.5 and SID, which the CPU sees next state. | None. READY isn't used. |
| [Altair 8800](Altair8800.md) | 8080, 2 MHz | One 8080 state. | The CPU, then `Bus.Tick` (the serial boards, printer interface, terminal, cassette, disk), then INT, then the card in the slot and the front panel, both by READY, all of which the CPU sees next state. | None but North Star's controller's, which holds READY low until the disk's next byte, up to 64 µs. The front panel stops the CPU by holding READY low. |
| [IMSAI 8080](Imsai8080.md) | 8080, 2 MHz | One 8080 state. | The CPU, then `Bus.Tick` (the SIO 2, the MIO with its cassette, the VIO-C's scan, and the terminal), then the PIC-8, then the front panel's READY, then the FIF, one state of its own 8080 and one of its board. The CPU sees INT, READY and the FIF's HOLD next state. | The FIF takes the bus with HOLD for each byte it moves, and from an `OUT $FD` until it has read the byte. The front panel stops the CPU by holding READY low. |
| [Processor Technology Sol-20 and Sol-10](Sol.md) | 8080A, 2.045455 MHz (14.31818 MHz / 7) | One 8080 state. | The CPU, then the board's wait-state flip-flop, then `Bus.Tick` (the display's deferred dot clock and, while active, the keyboard), then any S-100 cards, then READY set for the next state. | Wait states: the board holds READY low for one state on every access to its own 4 KB block (`$C000-$CFFF`, or `$0000-$0FFF` during the first four `DBIN` reads after reset while `PHANTOM` swaps `ADR15` and `ADR14`) and on every `IN` or `OUT` (`$00-$FF`), plus any states an S-100 card holds READY low. A CPU access to display RAM (`$CC00-$CFFF`) during active scanout takes no extra wait state beyond the board's one, and blanks the character cell the display was fetching. |
| [Xerox Alto II and I](XeroxAlto.md) | Microcoded, 170 ns a cycle (5.882353 MHz) | One cycle, which runs a microinstruction unless it waits on the memory or the clock is stopped; an instruction step is one microinstruction, run once the memory is ready. | The display's cycle start (the running task), then the engine, then the display's cycle end (the picture, sync and wakeups), the disk controller, and typing. | A microinstruction that loads MAR, reads MD or stores MD too early in the memory cycle is suspended and tried again the next cycle. The one after a `RDRAM` or `WRTRAM` takes a cycle more. |
| [Apple Lisa](Lisa.md) | 68000, 5.09376 MHz | One 68000 bus cycle or internal slot, of several clocks; while the power is off, one COP cycle. `Run(ulong)` counts 68000 clocks. | Typing and the mouse, then `LisaBus.RunTo` the step's clock: the video, then the VIAs, both COPs and the floppy disk controller's 6504, each cycle in the order it ends; then the interrupt level, then the 68000. | Memory cycles start on a 4-clock boundary, in step with the video's, and a cycle waits for the next; the VIAs' cycles and the interrupts' acknowledges also wait for the 68000's E clock. A double bus fault halts the 68000 and the next step resets the system. |
| [Atari ST](AtariST.md) | 68000, 8.0106 MHz on ST, Mega ST and STacy; 8.021247 MHz on the PAL STE and Mega STE | One 68000 bus cycle or internal slot, of several clocks. `Run(ulong)` counts the board's clocks, including when a Mega STE doubles its CPU speed. | `StBus.RunTo` the step's clock: the GLUE's counters and the video, a slot of four clocks at a time, then the 68901's timers, the floppy disk controller and its DMA, the sound chip, and the keyboard's 6301 and the 6850s; then the interrupt level, then the 68000. | A cycle to memory, the Shifter or the DMA chip waits for one of the four-clock slots the 68000 has in turn with the video. The 68901 waits four clocks, CPU accesses to the [PSG](AtariSTTiming.md) wait one board clock, and the 6850s wait for the 68000's E clock. Blitter writes to the PSG get no PSG-specific wait in the model. Disk DMA takes the bus for 16 bytes at a time; an address nothing answers ends in a bus error after 64 clocks. A double bus fault halts the 68000 until the reset switch. On the Mega STE at 16 MHz, a bus cycle starts with the board's next clock and takes as long as at 8, and only the 68000's internal clocks and what its cache answers are faster. |
| [Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD, Classic](Macintosh.md) | 68000, 7.8336 MHz | One 68000 bus cycle or internal slot, of several clocks. `Run(ulong)` counts 68000 clocks. | `MacBus.RunTo` the step's clock: the VIA and the sound, the keyboard, the video, the clock's seconds, the serial controller and its ports, and the mouse; then the interrupt level, then the 68000. | A main memory cycle waits for a four-clock slot the screen and the sound leave free, a ROM or disk controller cycle for the end of any slot, the serial controller's for every other slot's, and the VIA's for the 68000's E clock. The SE's memory cycles wait for its own gate array's slots, and its SCSI transfers until the controller has a byte, or end in a bus error. A double bus fault halts the 68000 until the reset switch. |
| [Macintosh SE/30](MacintoshHardware.md#the-macintosh-se30) | 68030, 15.6672 MHz | One 68030 instruction, or the start of an exception. `Run(ulong)` counts 68030 clocks. | `MacSe30Bus.RunTo` the step's clock, and during the step that of each access to a device, in periods of the E clock, 20 clocks: both VIAs, the keyboard and the Apple Desktop Bus, the video, the serial controller and its ports, the sound chip and the clock's seconds; then the interrupt level, then the 68030. | Wait states: memory, the ROM and most devices answer in four clocks, a read of the sound chip in five, a VIA at the end of the next whole period of the E clock, and the serial controller once 35 clocks have passed since its last access. Memory's refresh holds an access for up to four clocks of every 244. A SCSI transfer without a byte to move ends in a bus error after 265 ms, and an address that nothing answers in one after 16 µs. |
| [MSX](Msx.md) | Z80, 3.579545 MHz; the FS-A1ST's R800, 7.15909 MHz, in turn | One T-state; the R800's, half of one, by which that machine's clock counts. | INT (the VDP's, and the CX5M's FM unit's) set, then the CPU, then `Bus.Tick`, after every second clock of the R800: three VDP clocks, or six of the NMS 8250's V9938 or the later models' V9958, the sound chip, the YM2413 of the last two, the CX5M's FM unit, the FS-A1ST's system IC, the printer port, the disk interface's chip, their clock chip, the typing and, with its motor on, the cassette. | WAIT holds each opcode fetch for one T-state, and each access to the CX5M's FM registers; the R800's accesses by where they go (`MsxR800Waits`). |
| [ZX Spectrum](Spectrum.md) | Z80, 3.5 MHz, and 3.5469 MHz from the 128 on | One T-state of the ULA's clock. | INT (the ULA's) set, then the CPU, then `Bus.Tick`: the ULA's picture, the sound, the typing, a ZX Printer, a ZX Interface 1's serial port and tape, and the +2A's and +3's printer port and disk controller. | The ULA stops the CPU's clock, not using WAIT, while it reads the RAM that the CPU is about to use: up to six T-states. On the +2A and +3 the gate array holds it with WAIT, for up to seven. A ZX Interface 1 holds it with WAIT at port `$E7` until a Microdrive's byte is there. `Processor.CycleCount` counts only those in which the CPU ran. |
| [ZX81 and ZX80](Zx81.md) | Z80, 3.25 MHz | One T-state. | INT (the refresh address's bit 6), NMI and WAIT (the ULA's) set, then the CPU, then the character's fetch or its dots at the refresh, then the pulses and the picture, then a ZX Printer, then the typing. | The ZX81's ULA holds WAIT while its NMI lasts, 16 T-states of a line's 207, unless the Z80 is halted. None on the ZX80. |
| [Jupiter Ace](JupiterAce.md) | Z80, 3.25 MHz | One T-state. | INT (the picture's, lines 248 to 255) and WAIT set, then the CPU, then the picture, the sound, the tape and the typing. | WAIT holds accesses to `$2400` to `$27FF` and `$2C00` to `$2FFF` while the counters read a line of text, for up to 128 T-states. |
| [Amstrad CPC](AmstradCpc.md) | Z80, 4 MHz | One T-state. | INT (as the gate array had it three T-states ago) and WAIT set, then the CPU, then an `OUT` that has begun, to the gate array and the 6845, then the interrupt acknowledge, then `Bus.Tick`: every fourth T-state the 6845, the gate array's picture and the sound, and in each the typing, the printer port and the disk controller. | The gate array holds WAIT in three T-states of every four, so each access to the memory or a port waits for its turn, and instructions take whole microseconds. |
| [IBM PC and PC XT](IbmPc.md) | 8088, 4.772727 MHz | One 8088 clock: 3 dots of the 14.31818 MHz clock. | INTR (the 8259's) and READY set, then the CPU, then `Bus.Clock`: the DMA and refresh logic, the 8253 every fourth clock, and the keyboard, the speaker, the cassette, the diskette adapter, an XT's fixed disk adapter, the serial port and the display adapter. | One wait state for a port and for a DMA transfer, READY while the DMA controller has the bus, and what the display adapter adds in its memory: four to nine on the CGA, and three to five on the monochrome adapter, at its 6845's ports too. |
| [IBM PC AT](IbmPcAt.md) and [286 clone](IbmPcAt.md#the-286-clone) | 80286, 6 or 8 MHz; the clone's, 12 to 25 MHz | One processor clock. | The second 8259's and the first one's requests, INTR, HOLD, RESET and READY set, then the CPU, then `Bus.StepClock`: the DMA and refresh logic, the keyboard, and on the 14.31818 MHz crystal, the remainder carried, the timer, the speaker, the disk adapters, the serial port and the display adapter. | One wait state for the RAM and ROM, four for a byte and ten for a word on the 8-bit channel, and what the display adapter adds in its memory, or the monochrome adapter at its 6845's ports. The clone's channel, refresh and DMA take the time that they take in an 8 MHz AT, to the next whole clock. |
| [IBM PCjr](Pcjr.md) | 8088, 4.772727 MHz | One 8088 clock: 3 dots of the 14.31818 MHz clock. | INTR (the 8259's), NMI (the keyboard's) and READY set, then the CPU, then the board's clock: the 8253, and the video, the sound, the keyboard, the cassette, the diskette adapter and the serial port. | None for ROM, two for a port, up to five for the RAM, of which the video leaves the CPU one cycle in 16 dots, and 32 of the sound chip's clocks for a write to it. |
| [Tandy 1000 and 1000 SX](Tandy1000.md) | 8088, 4.772727 MHz, or by a port 7.15909 MHz on the SX | One 8088 clock: 3 dots of the 14.31818 MHz video clock, or 2. | INTR (the 8259's) set, then the CPU, then `Bus.Tick`: the 8253 every 12 dots, then the video, the sound, the joysticks, the keyboard, the floppy controller, the printer port, the 8237, the serial port and the hard disk card by dots, and the 8259's requests. | One wait state for a port, as many as 32 of the sound chip's clocks take for a write to it, and none to two for the RAM that the video shares, or up to four at 7.16 MHz. The ROM and the CPU's own RAM have none. |
| [TI-99/4A](Ti99.md) | TMS 9900, 3 MHz | One processor step: an instruction, or the RESET, LOAD or interrupt sequence, or a pass of the idle state, of several clocks; one clock while HOLD is held. `Run(ulong)` counts processor clocks. | The 9901's INT2 (the VDP's INT), the keyboard's rows and the processor's interrupt level set, then the processor, then the step's clocks (up to an access's own clock before each access to a chip, a card's registers or a CRU bit that time changes) on the typing, the 9901's timer, the VDP (its own 10.738635 MHz crystal, the remainder carried), the sound chip (every 48 VDP clocks), the cassette and the I/O port's peripherals. | Wait states, 4 clocks for each memory cycle outside the ROM, the scratchpad and a modified console's own 32K, the sound chip's READY on a write, and the clocks the I/O port held READY (added after the processor's step), are in the step's clocks. |

## Held 6502 cycles

The 6502 cores take RDY as `ProcessorSignals.ReadyStall` (also `ReadStall`). An NMOS 6502 holds only reads; the CMOS
variants hold writes too. On a held read the core reads on the bus, sets the cycle's `IsStalled` and puts its state
back as it was, so the next cycle reads again: a held read reaches the bus on every held cycle and once more when it
completes, as the chip repeats it (MOS's MCS6500 hardware manual; Altirra Hardware Reference Manual, section 4.9). A
held CMOS write stays off the bus until the cycle that completes it. `IBus<TAddress, TData>` states this contract.

Only the Atari (WSYNC) and the C64 (bad lines) assert RDY. The Atari's bus lets each repeat through, with its side
effects: the PIA's repeated data reads act as one, as the chip's do. The C64's bus reads without side effects while
it holds the CPU, so a held read's side effects run once, on the cycle that completes it.

## Status, reset and instruction steps

Every core reports its state with `ProcessorExecutionStatus`, in the same terms:

| Status | Meaning | 6502 | Z80, 8080 | 6800 | 6809 |
| --- | --- | --- | --- | --- | --- |
| `Running` | Running an instruction, or an interrupt's or reset's sequence. A line that holds it for a cycle leaves it running. | RDY held: `IsHeld` | WAIT or READY held: `IsHeld`. The Z80's BUSRQ, taken at the end of a machine cycle, and the 8080's HOLD, taken in the middle of one: `IsBusReleased`, which leaves the status as it was | HALT holding it: `IsHeld` | HALT holding it between instructions: `IsHeld` |
| `Waiting` | Waiting for an interrupt or reset, with no instruction in progress: `IsWaiting`. | WAI (65C02 and later) | HALT (the 8080's HLT) | WAI | SYNC, CWAI |
| `Stopped` | Stopped until reset. | STP (65C02 and later), or an NMOS JAM, which `IsJammed` tells apart | never | never | never |

`Reset()` on each core, and its RESET line:

| CPU | `Reset()` | The RESET line |
| --- | --- | --- |
| 6502 | A pulse: starts the seven-cycle sequence, which loads the program counter from `$FFFC` in its last two cycles. Until the clock runs, the program counter keeps its value. `IsResetting` is set while it runs. | Starts the sequence on its asserting edge; held, it holds the sequence before the vector's high byte. |
| 6800 | A pulse: starts the reset sequence, which loads the program counter from `$FFFE`. `IsResetting` is set while it runs. | Starts the sequence; held, or with HALT held, it holds the sequence before the vector's read. |
| 6809 | A pulse: starts the seven-cycle sequence, which loads the program counter from `$FFFE`. `IsResetting` is set while it runs. | Starts the sequence; held, it holds the sequence before the vector's read. |
| Z80, 8080 | Takes effect at once: the program counter is 0 and the next cycle fetches from it. | Resets on its asserting edge; holding it doesn't hold the processor. |

A machine's reset is the button or switch it had, which isn't always the CPU's RESET:

| Machine | Reset |
| --- | --- |
| Apple-1, Apple II, Apple IIgs, CoCo, Altair, IMSAI, Sol, Kaypro, Model II, PET, VIC-20, C64, Model 400 | `Reset()`: the CPU's RESET and the devices the reset line reaches, keeping RAM (on the Sol, rearms the four-read `PHANTOM` overlay and clears onboard latches while keeping RAM). |
| Apple III | `Reset()` as CONTROL-RESET. `PressReset(control)` is the key: with the environment's NMI enable clear it does nothing; with it set, RESET alone raises NMI, and CONTROL-RESET resets the processor, or in Apple II emulation raises NMI too. |
| TRS-80 Model I, Model III | `Reset()` presses the reset button, which raises the Z80's NMI rather than its RESET. |
| Atari 400 and 800 | `PowerOn()` resets the CPU. SYSTEM RESET (`AtariKeyboard.SystemReset`) is an NMI through ANTIC, not the CPU's RESET. |
| Atari XL and XE | `PowerOn()` clears RAM and resets the machine. RESET (`AtariKeyboard.SystemReset`) resets the CPU, the PIA and ANTIC, keeping RAM. |
| BBC Micro | `PressBreak()`: BREAK resets the CPU and the user VIA. |
| TRS-80 Model 100 | `Reset()` is `PowerOn()`, as its RESET button is. |
| Apple Lisa | `PressReset()`: the reset switch, which resets the system as a double bus fault does: the boards, the floppy disk controller's 6504 and the 68000, keeping memory. |
| Atari ST | `PressReset()`: the reset switch, which resets the 68000 and every chip but the 6850s, the clock of the models with one and the STE's volume control, keeping memory. |
| Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD, Classic | `PressReset()`: the reset switch, which resets the 68000, the VIA, the serial and disk controllers and the Plus's and SE's SCSI controller, keeping memory. |

`StepInstruction(maximumCycles)` runs to an instruction boundary and returns a `StepStop` saying why it returned:

- `InstructionRetired`: an instruction finished.
- `InterruptEntered`: an interrupt's response reached the boundary, and the handler's first instruction is next. On
  the Z80 in mode 0 and on the 8080, the response includes the opcode the device gave. A step that starts partway
  through a response, after one that ran out of budget, may not see it and report `InstructionRetired`: the Z80 in
  mode 0 shows the response only in its acknowledge, and the 8080 loops look only at the first state after a
  boundary, as an RST instruction's internal cycle looks like a response too. A RESET edge that abandons a Z80's or
  8080's response partway still leaves the step reporting `InterruptEntered`.
- `ResetCompleted`: a reset sequence reached the boundary. Only the 6800, the 6809, the TMS 9900, the Lisa, the
  Macintosh, the Atari ST and the Apple IIgs report it.
- `Waiting` or `Stopped`: the processor waits or is stopped, and nothing in its inputs resumes it.
- `BudgetExhausted`: the budget ran out first.

The loops differ in a few ways, which the stop kinds don't hide:

- **6502 cores and machines** run on through an interrupt's or reset's sequence to the instruction after it, so they
  report only `InstructionRetired`. They report `Waiting` or `Stopped` once the processor waits or stops, including
  for the WAI or STP that made it.
- **Z80, 8080, 6800 and 6809 cores and machines** stop at the first boundary. The Z80 and 8080 cores, the Models I,
  II and III, the Kaypro, the Altair, the IMSAI and the Sol report `InstructionRetired` for the HALT that made the processor wait, and
  `Waiting` from the next step. The Model 100, the 6809 core, the CoCo and the 6800 Model 400 report `Waiting` for
  the instruction that made it wait.
- **The Apple IIgs** stops at the 65C816's first boundary too, and reports `InterruptEntered` for an interrupt's
  sequence and `ResetCompleted` for a reset's. It reports `Waiting` or `Stopped` for the `WAI` or `STP` that made it so,
  and a waiting processor runs one cycle a step.
- **The Lisa** stops at the 68000's first boundary, as these do, and reports `InterruptEntered` for an interrupt's,
  trace's or address or bus error's sequence and `ResetCompleted` for a reset's. It reports `Waiting` for the `STOP`
  that made the 68000 wait. A prefetch refill after new registers runs on into the next instruction, and a double
  bus fault on into the reset it causes.
- **The Macintosh and the Atari ST** stop as the Lisa does, but a double bus fault halts their 68000, which they
  report as `Stopped`.
- **A waiting processor that nothing wakes**: the cores, the Models I, II and III, the Kaypro, the Altair, the IMSAI and the Sol return
  `Waiting` at once, without a cycle. The 6502 machines, the 6800 Model 400 and the Model 100 run one cycle, so their
  devices advance, and then return `Waiting` (or `Stopped`). The CoCo runs its cycles to the budget and returns
  `BudgetExhausted`.
- **Default budgets**: the 6502 core takes 16 cycles and the other cores 64. Among the machines, the Apple-1, Apple II,
  Apple III, PET, VIC-20, BBC, Altair, IMSAI, Sol, Model 100 and 6502 Model 400 take 32, the C64 96, the CoCo, Kaypro, TRS-80
  Models I, II and III and 6800 Model 400 64, and the Atari 512 CPU cycles, as `WSYNC` can hold an instruction for
  more than a line. The Lisa, the Macintosh and the Atari ST take 1,024 clocks, on the Mega STE at 16 MHz
  twice as many of its 68000's, and the Apple IIgs 256 of its own.

Each loop is the machine's own, as its order of chips and lines is. They share only the stop policy:
`ProcessorExecutionResult.StopFor` names a waiting or stopped status, and `ProcessorExecutionResult.SequenceStop`
names the sequence that reached the boundary.

## Source

Each row comes from the machine's `StepCycle` and the bus's `Tick`, `Read` and `Write`:

- [`Apple2Machine`](../src/Retrocore.Machines.Apple2/Apple2Machine.cs),
  [`Apple2gsMachine`](../src/Retrocore.Machines.Apple2gs/Apple2gsMachine.cs) and
  [`Apple2gsClock`](../src/Retrocore.Machines.Apple2gs/Apple2gsClock.cs),
  [`Apple3Machine`](../src/Retrocore.Machines.Apple3/Apple3Machine.cs),
  [`AtariMachine`](../src/Retrocore.Machines.Atari/AtariMachine.cs) and
  [`Antic`](../src/Retrocore.Machines.Atari/Antic.cs),
  [`C64Machine`](../src/Retrocore.Machines.Commodore/C64/C64Machine.cs) and
  [`VicII`](../src/Retrocore.Machines.Commodore/C64/VicII.cs),
  [`BbcMachine`](../src/Retrocore.Machines.Acorn/BbcMachine.cs) and
  [`BbcBus`](../src/Retrocore.Machines.Acorn/BbcBus.cs),
  [`CocoMachine`](../src/Retrocore.Machines.Coco/CocoMachine.cs) and
  [`CocoBus`](../src/Retrocore.Machines.Coco/CocoBus.cs),
  [`PetMachine`](../src/Retrocore.Machines.Commodore/PetMachine.cs),
  [`Vic20Machine`](../src/Retrocore.Machines.Commodore/Vic20/Vic20Machine.cs).
- [`Trs80Machine`](../src/Retrocore.Machines.Trs80/Trs80Machine.cs),
  [`Trs80Model3Machine`](../src/Retrocore.Machines.Trs80/Trs80Model3Machine.cs),
  [`Trs80Model2Machine`](../src/Retrocore.Machines.Trs80/Trs80Model2Machine.cs) and
  [`Z80Dma`](../src/Retrocore.Machines.Chips/Z80/Z80Dma.cs),
  [`KayproMachine`](../src/Retrocore.Machines.Kaypro/KayproMachine.cs),
  [`Trs80Model100Machine`](../src/Retrocore.Machines.Trs80Model100/Trs80Model100Machine.cs),
  [`AltairMachine`](../src/Retrocore.Machines.Altair/AltairMachine.cs),
  [`ImsaiMachine`](../src/Retrocore.Machines.Imsai/ImsaiMachine.cs),
  [`SolMachine`](../src/Retrocore.Machines.Sol/SolMachine.cs),
  [`SolBus`](../src/Retrocore.Machines.Sol/SolBus.cs) and
  [`S100FrontPanel`](../src/Retrocore.Machines.S100/S100FrontPanel.cs).
- [`Apple1Machine`](../src/Retrocore.Machines.Apple1/Apple1Machine.cs) and
  [`Apple1Bus`](../src/Retrocore.Machines.Apple1/Apple1Bus.cs).
- [`Osi400Machine`](../src/Retrocore.Machines.Osi/Osi400Machine.cs),
  [`Osi400M6502Machine`](../src/Retrocore.Machines.Osi/Osi400M6502Machine.cs),
  [`Osi400M6800Machine`](../src/Retrocore.Machines.Osi/Osi400M6800Machine.cs) and
  [`Osi400Bus`](../src/Retrocore.Machines.Osi/Osi400Bus.cs).
- [`LisaMachine`](../src/Retrocore.Machines.Lisa/LisaMachine.cs) and
  [`LisaBus`](../src/Retrocore.Machines.Lisa/LisaBus.cs),
  [`MacintoshMachine`](../src/Retrocore.Machines.Macintosh/MacintoshMachine.cs) and
  [`MacBus`](../src/Retrocore.Machines.Macintosh/MacBus.cs),
  [`StMachine`](../src/Retrocore.Machines.AtariST/StMachine.cs) and
  [`StBus`](../src/Retrocore.Machines.AtariST/StBus.cs).
- The 6502's held cycles: [`Processor`](../src/Retrocore.Cpu.M6502/Processor.cs).
