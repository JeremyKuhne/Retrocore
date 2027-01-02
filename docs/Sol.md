# The Processor Technology Sol-20 and Sol-10

Retrocore's Sol-20 and Sol-10 are [`SolMachine`](../src/Retrocore.Machines.Sol/SolMachine.cs): an 8080A at
`14.31818 MHz / 7` (~2.045455 MHz), the state-exact 1-T-state onboard memory and I/O wait-state generator, the
4-`DBIN` `PHANTOM` reset swap, 64×16 video (`MCM6574`/`MCM6575`), the capacitive keyboard (85 keys on Sol-20,
70 keys on Sol-10), the onboard serial and parallel ports, two CUTS Kansas City cassette recorders, and up to five
S-100 expansion slots on the Sol-20. This guide covers what is emulated, how to configure and debug it, the North Star
DOS console personalization recipe, and [what is not emulated yet](#not-emulated-yet).

## The machine

Both models share the Sol-PC mainboard (*Sol Systems Manual*, 730000, 4th printing, Feb 1978, §I and §8.3–§8.6;
schematics `102002` Sheets 1–5 and `104002`):

| | Sol-20 (`sol20`, default) | Sol-10 (`sol10`) |
| --- | --- | --- |
| S-100 slots | Five on the backplane | None |
| Memory | 0 to 48 KB S-100 RAM at `$0000` (48 KB default) + 1 KB system RAM | 1 KB onboard system RAM only |
| Keyboard | 85 keys (70 main + 15-key arithmetic keypad) | 70 main keys (no keypad) |

### Memory map and reset

| Addresses | Region |
| --- | --- |
| `$0000`–`$BFFF` | S-100 RAM on Sol-20 (up to 48 KB via `ramKilobytes`); unmapped reads float high (`$FF`) |
| `$C000`–`$C7FF` | Plug-in personality module ROM (`SOLOS`, `CONSOL`, `BOOTLOAD`, or `DPMON`). A 1 KB module occupies `$C000`–`$C3FF`; `$C400`–`$C7FF` reads `$FF`. |
| `$C800`–`$CBFF` | 1 KB onboard system RAM |
| `$CC00`–`$CFFF` | 1 KB onboard display RAM (64×16 characters) |
| `$D000`–`$FFFF` | S-100 bus space (up to five cards on Sol-20; unmapped reads `$FF`) |

**4-`DBIN` `PHANTOM` reset.** On power-on or restart (`POC*`, or holding `UPPER CASE` + `REPEAT`), `PHANTOM` swaps
`ADR15` and `ADR14` for the first four `DBIN` memory reads so addresses `$0000`–`$0FFF` read the personality ROM at
`$C000`–`$CFFF`. SOLOS's opening `JMP $C1AF` jumps into `$C000` before `PHANTOM` expires.

**Wait states.** The onboard wait generator (`U53`/`U54`/`U70`/`U71`) inserts exactly one T-state wait on every
`IN`/`OUT` cycle (`$00`–`$FF`) and on every onboard memory cycle (`$C000`–`$CFFF`, or `$0000`–`$0FFF` while
`PHANTOM` is active), plus any `READY` wait states asserted by S-100 expansion cards.

### Ports `$F8`–`$FF`

| Port | Read | Write |
| --- | --- | --- |
| `$F8` | Serial status: bit 0 `SCD`, 1 `SDSR`, 5 `SCTS` (active-low); 2 `SPE`, 3 `SFE`, 4 `SOE`, 6 `SDR`, 7 `STBE` (active-high). Idle disconnected value is `$A3`. | Bit 4 `SRTS` |
| `$F9` | Serial data (`IM6402` UART) | Serial data |
| `$FA` | Bit 0 `KDR` (key ready), 1 `PDR` (parallel input ready), 2 `PXDR` (parallel output ready) — all active-low; 3 `TFE`, 4 `TOE`, 6 `TDR`, 7 `TTBE`; bit 5 floats high (`1`). | Bit 3 `PIE`, 4 `PUS`, 5 tape speed (`1` = 300 baud, `0` = 1200 baud), 6 Tape 2 motor, 7 Tape 1 motor |
| `$FB` | CUTS tape data | CUTS tape data |
| `$FC` | Keyboard data (clears `KDR`) | — |
| `$FD` | Parallel input data | Parallel output data |
| `$FE` | Bit 0 `OK SCR` (250 ms scroll timer running), bit 1 `SCAN ADV`; bits 2–7 float high (`$FC`). | Bits 0–3 first display RAM row (`TopRow`), bits 4–7 first displayed row (`FirstDisplayedRow`) |
| `$FF` | `S2` sense switches (open = `1`, closed = `0`; default `$FF`) | — |

Unanswered ports (`$00`–`$F7`) float high and read `$FF`.

### Video, keyboard, ports, and cassette

- **Video (`SolDisplay`).** 64×16 cells of 9×13 dots (`576×208` active picture, `918×260` total dots at
  `14.31818 MHz`, ~59.99 fields/s). Bit 7 of each display byte enables the cursor (`solid`, `blinking`, or `none`).
  `MCM6574` draws geometric control symbols for `$00`–`$1F`; `MCM6575` draws two-letter ASCII mnemonics; seven
  descender glyphs (`, ; g j p q y`) shift down 3 scanlines inside `U25`. Writing `$FE` updates the hardware scroll
  pointer and triggers the 250 ms scroll one-shot. When the CPU accesses `$CC00`–`$CFFF` during active scanout, the
  CPU wins immediately (`MEM GO` contention) and blanks the character cell the display was fetching.
- **Keyboard (`SolKeyboard`).** Capacitive matrix matching Table 7-4 and the `U18` PROM: standard ASCII `$00`–`$7F`
  plus eight high-bit special keys (`MODE` `$80`, `←` `$81`, `CLEAR` `$8B`, `LOAD` `$8C`, `HOME` `$8E`, `→` `$93`,
  `↑` `$97`, `↓` `$9A`). Three indicator LEDs track `SHIFT LOCK`, `UPPER CASE`, and `LOCAL`. Holding `UPPER CASE` and
  `REPEAT` together triggers a hardware restart. In Retrocore Desktop, **Keyboard** on the status bar opens the
  interactive 85-key Sol-20 or 70-key Sol-10 window (right-click `CTRL`, `SHIFT`, `UPPER CASE`, `REPEAT`, or `BREAK`
  to hold them). On the Sol-10, physical numeric keypad keys are ignored.
- **Serial (`SolSerial`).** `IM6402` UART with `S3` baud rate (`serialBaudRate` / `baudRate`, default 9600), `S4`
  data bits (`5`–`8`), parity (`none`/`even`/`odd`), stop bits (`1`/`2`), and half-duplex (`serialHalfDuplex`).
  `LOCAL` loops transmit back to receive locally; `BREAK` holds spacing break frames on the line (or sends a single
  break pulse via `retro/key`).
- **Parallel (`SolParallel`).** 8-bit bidirectional parallel port at `$FA`/`$FD` supporting Retrocore printers via the
  `printer` option ([Printers.md](Printers.md)).
- **CUTS cassette (`SolCassette`).** Kansas City / CUTS FSK modem at 1200 baud (one cycle of 1200 Hz = `1`, half
  cycle of 600 Hz = `0`) and 300 baud (eight cycles of 2400 Hz = `1`, four cycles of 1200 Hz = `0`) with two
  independent recorders (`cassette1` / `cassette` and `cassette2`) supporting `.wav` recordings, `.svt` (Solace Virtual
  Tape format 1), and `.ent` (SOLOS `ENTR` text scripts). By default `fastCassette` accelerates execution while either
  recorder motor is energized. Text tapes (`.ent` and `.svt`) are parsed strictly with 1-based line-numbered errors
  and synthesized into phase-continuous 9,600 Hz CUTS waveforms (honoring `.svt` `S` silence and `C` carrier timing,
  `B 1200`/`B 300` baud changes including between `H` and `D`, and `\XX` escaped header bytes, with at least 3.4 s
  lead-in mark carrier before the first block to cover SOLOS `StartMotor` spin-up; `MM` carrier markers and per-byte
  error flags in `D` records are rejected). They are mounted read-only without registering a WAV save-back codec.

### Personality modules and ROMs

SOLOS and the North Star controllers' PROMs come from [the ROM library](Roms.md): from your own places, or the SDK's
build, of [`Solos.asm`](../src/Retrocore.Machines.Sol/Roms/Solos.asm) for SOLOS.

The North Star controllers' PROMs come from it whichever module there is, unless `roms` is text or there is a
`romDirectory`. The other modules, and SOLOS with `roms` as text, a `romDirectory` or a `rom`, follow [the older
rule](Development.md#roms-dumps-or-the-sdks-build). SOLOS is then built from its source when no dump is
present (`roms: "auto"`) or when `roms: "sdk"` is requested. To run an external dump instead, supply
personality ROM dumps in `romDirectory` or via `RETROCORE_SOL_ROMS` (checking the directory and its `sol20/`
subfolder); `roms: "dumps"` refuses to fall back to the SDK source. The `consol`, `bootload`, and `dpmon` modules
have no SDK sources and require dumps (`roms: "sdk"` is refused for them). Optional character generator dumps
`6574.bin` / `6575.bin` load from `characterGenerator`, or by the older rule from beside the module's; otherwise built-in patterns
transcribed from Figures 8-5 and 8-6 are used.

| `personality` | Files searched | Notes |
| --- | --- | --- |
| `solos` (default) | `solos.bin`, `4.1_s3.bin` | 2 KB standard monitor with tape commands (`DUMP`, `ENTR`, `EXEC`, `GET`, `SAVE`, `XEQ`, `TERM`, `SET`) |
| `consol` | `consol.bin` | 1 KB console module (no tape file commands; upper 1 KB reads `$FF`) |
| `bootload` | `bootload.bin` | 2 KB SOLOS variant with `TERM` replaced by the Helios II bootstrap |
| `dpmon` | `dpmon.bin` | 2 KB Micro Complex monitor (1981) |

### ROMs with symbols and no source

SOLOS also has a [**symbol file**](../src/Retrocore.Machines.Sol/Roms/Symbols/Solos.SolosRom.asm), and the North Star
controllers' PROMs [have theirs](../src/Retrocore.Machines.S100/Roms/Symbols), each with its names, documentation and
addresses but none of its instructions. Where the source isn't there, the debugger makes a listing from the file and the
installed ROM, and stops, steps and sets breakpoints in it. A source of your own, `Sol\Solos.asm`,
`S100\NorthStarBoot.asm` or `S100\NorthStarDoubleDensityBoot.asm` in `Sdk\Roms` in Retrocore's data folder, is used in
place of either. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) has the rules, which are the same here.

`Retrocore.Debug --symbols sol <folder>` makes SOLOS's file again after a change to its source, and `--symbols s100` the
controllers'.

## Launch configuration

Launch a Sol in VS Code or Retrocore Desktop with `"machine": "sol"`:

| Option | Default | Description |
| --- | --- | --- |
| `model` | `sol20` | `sol20` (five S-100 slots, 85 keys) or `sol10` (no slots, 70 keys). |
| `personality` | `solos` | `solos`, `consol`, `bootload`, or `dpmon`. |
| `roms` | | The sets and chips of [the ROM library](Roms.md), or for the older rule `auto` (use dumps if found, else build SOLOS from `Solos.asm`), `sdk` (always build SOLOS from source; refused for other modules or explicit `rom`), or `dumps` (require dumps). |
| `rom` | | Explicit personality ROM file path or name in `romDirectory`/`RETROCORE_SOL_ROMS`. |
| `ramKilobytes` | `48` | Sol-20 S-100 RAM (`0`–`48` KB); ignored on Sol-10. |
| `characterSet` | `6574` | `6574` (geometric symbols) or `6575` (ASCII mnemonics). |
| `characterGenerator` | | Optional path to `6574.bin` or `6575.bin`. |
| `blankControlCharacters` | `false` | `S1-3`: blank `$00`–`$1F`. |
| `reverseVideo` | `false` | Dark characters on a light background. |
| `cursor` | `solid` | `solid`, `blinking`, or `none`. |
| `upperCase` | `false` | Start with the `UPPER CASE` latch engaged. |
| `senseSwitches` / `switches` | `255` | `S2` sense switches (`$00`–`$FF`) read by `IN $FF`. |
| `cassette1` / `cassette` | | `.wav`, `.svt`, or `.ent` tape mounted on Recorder 1. |
| `cassette2` | | `.wav`, `.svt`, or `.ent` tape mounted on Recorder 2. |
| `fastCassette` | `true` | Run unthrottled while a cassette motor is on. |
| `diskController` | `none` | Sol-20 only: `northStar` (or `true`) fits the single-density MDS-A controller (`$E800`–`$EBFF`, 3 drives, `EXEC E900`); `northStarDoubleDensity` fits the double-density MDS-A-D controller (`$E800`–`$EBFF`, 4 drives, `EXEC E800`); `helios` fits the Helios II controller at ports `$F0`–`$F7`. When omitted with `disks`, a `.raw` or zipped `.raw` image selects `helios`, any 179,200-byte `.nsi` image or more than 3 drives selects `northStarDoubleDensity`, and anything else selects `northStar`. |
| `disks` | | Sol-20 only: up to 3 `.nsi` images on MDS-A (`northStar1`–`northStar3`, single density only), up to 4 on MDS-A-D (`northStar1`–`northStar4`, double or single density), or Helios II `.raw`/`.zip` images (`helios0`–`heliosN`). |
| `fastDisk` | `true` | Sol-20 only: run unthrottled while the North Star MDS-A, MDS-A-D, or Helios II controller is active. |
| `serialBaudRate` / `baudRate` | `9600` | `S3` baud rate (`0`–`9600`). |
| `serialDataBits` | `8` | `S4` data bits (`5`–`8`). |
| `serialParity` | `none` | `none`, `even`, or `odd`. |
| `serialStopBits` | `2` | `1` or `2`. |
| `serialHalfDuplex` | `false` | `S4-6` half-duplex loopback. |
| `printer` | `none` | Printer connected to the parallel port ([Printers.md](Printers.md)). |
| `screen` | `white` | Monochrome monitor tint (`white`, `green`, or `amber`). |

The debug target exposes `sol/key` (optional `key` integer `0x100`–`0x154` and `pressed` boolean; returns `model`,
`upperCase`, `shiftLock`, and `local`) and accepts `SolKey` codes `0x100`–`0x154` on `retro/key` as momentary pulses
(with `SolKey.Break` emitting a single serial break pulse).

## North Star MDS-A and MDS-A-D disk controllers (Sol-20)

On the Sol-20, two shared North Star S-100 floppy controllers are supported at `$E800`–`$EBFF` with their own 2 MHz
clock paced against the Sol's 2.045455 MHz 8080A:

- **MDS-A (single density, `diskController: "northStar"` or `true`)** — the
  [`NorthStarController`](../src/Retrocore.Machines.S100/NorthStarController.cs) with three Shugart SA-400 drives
  (`northStar1`–`northStar3`, 89,600-byte `.nsi` images only). The 256-byte MDC-A4 boot PROM at `$E900`–`$E9FF` loads
  from `mds-a-boot.bin`, the two inverted 4-bit PROM halves `mdc-a4/LE8-20-3.BIN` (high nibble) and
  `mdc-a4/RE8-20-3.BIN` (low nibble), or falls back to the SDK's
  [`NorthStarBoot.asm`](../src/Retrocore.Machines.S100/Roms/NorthStarBoot.asm) source (mapping its symbols when the
  bytes match). Type `EXEC E900` at the SOLOS `>` prompt to boot drive 1.
- **MDS-A-D (double density, `diskController: "northStarDoubleDensity"`)** — the
  [`NorthStarDoubleDensityController`](../src/Retrocore.Machines.S100/NorthStarDoubleDensityController.cs) with four
  Shugart SA-400 drives (`northStar1`–`northStar4`), accepting both 179,200-byte double-density (512-byte sectors) and
  89,600-byte single-density (256-byte sectors) `.nsi` images. The 256-byte boot PROM at `$E800`–`$E8FF` loads from
  `mds-a-d-boot.bin` or `dpgm-e8-1.bin`, or falls back to the SDK's clean-room
  [`NorthStarDoubleDensityBoot.asm`](../src/Retrocore.Machines.S100/Roms/NorthStarDoubleDensityBoot.asm) source
  (mapping its symbols at `$E800` when the bytes match). Type `EXEC E800` at the SOLOS `>` prompt to boot drive 1
  (verified with `CPM-223DQ-48K-SSDD.NSI`).

When `diskController` is omitted and `disks` is provided, Retrocore scans the disk list: any 179,200-byte image or
more than three drives selects `northStarDoubleDensity`, and anything else selects `northStar`. In both cases the
Sol-20 still resets to `$0000` with `PHANTOM` armed into SOLOS.

The Sol-10 has no S-100 expansion slots and refuses `diskController` or `disks`.

## North Star DOS Sol console personalization recipe

Mounted North Star DOS disk images are kept completely unmodified (no silent auto-patching). Per the *North Star System
Software Manual* (Rev. 2.1, §I-G/H, pp. G-1..G-3 and H-1..H-3), North Star DOS dispatches console I/O through the four
jump slots at `$200D`–`$2018` (`COUT`, `CIN`, `TINIT`, and `CONTC`) into the 256-byte user area at `$2900`–`$29FF`
(single-density MDS-A) or `$2800`–`$28FF` (double-density MDS-A-D):

- `COUT` (`$200D`): outputs the character in `B`, **returns that character in `A`**, and preserves `B, C, D, E, H, L`.
- `CIN` (`$2010`): waits for a key, returns 7-bit ASCII in `A`, and preserves `B, C, D, E, H, L`.
- `TINIT` (`$2013`): initializes the console once at bootstrap without altering `SP`.
- `CONTC` (`$2016`): non-blocking Control-C check; returns **`Z = 1`** if `^C` (`$03`) was typed, or **`Z = 0`** if no
  key or any other key was typed.

To personalize a *copy* of a North Star DOS disk for the Sol's console, point `$200D`–`$2018` at this 31-byte
MIT-licensed stub in the user area (`$2900` SD / `$2800` DD), calling SOLOS's documented entry points
([`Solos.asm`](../src/Retrocore.Machines.Sol/Roms/Solos.asm) `CharacterOut` at `$C019` and `CharacterIn` at `$C01F`):

```asm
; $200D: JMP COUT   ; character in B -> returns character in A, keeps B..L
; $2010: JMP CIN    ; blocking input -> returns 7-bit ASCII in A, keeps B..L
; $2013: JMP TINIT  ; terminal initialization (no-op under SOLOS)
; $2016: JMP CONTC  ; non-blocking ^C check -> Z=1 iff ^C, else Z=0

COUT:
    push b
    call $C019          ; SOLOS CharacterOut (character in B; clobbers A)
    pop  b
    mov  a,b            ; North Star DOS requires A = output character on return
    ret

CIN:
    call $C01F          ; SOLOS CharacterIn (Z=1 when no key ready; keeps B..L)
    jz   CIN
    ani  $7F
    ret

TINIT:
    ret

CONTC:
    call $C01F          ; Z=1 when no key ready
    jz   NO_CONTC
    ani  $7F
    cpi  $03            ; Z=1 iff Control-C
    ret
NO_CONTC:
    ori  $01            ; clear Z when no key is waiting
    ret
```

## Projects (`sol20`, `sol10`, and `solos`)

Retrocore projects (`retrocore.json`, `sdk: "1"`, `cpu: "8080"`) support both `sol20` (48 KB S-100 RAM, loading at
`$0100`) and `sol10` (1 KB onboard system RAM, loading at `$CAB4`, SOLOS's `UserArea`, with the top 32 bytes
`$CBE0`–`$CBFF` reserved writable for SOLOS's stack). Both include `<machine.inc>` (`sdk/1/machines/sol/machine.inc`)
for ports `$F8`–`$FF`, screen geometry, RAM addresses, and SOLOS 1.3 entry points `$C000`–`$C022`.

The `solos` environment (`sdk/1/environments/solos/environment.inc`) builds a 1200-baud CUTS `.wav` tape holding one
executable SOLOS block (type `0x00`, project name truncated to five uppercase ASCII letters/digits, default `PROG`).
Launching with F5 mounts the tape in Recorder 1 (`cassette1`), boots SOLOS to its `>` prompt, types `XEQ`, and stops
at the program's entry address with source symbols mapped.

## Helios II disk memory system (Sol-20)

On the Sol-20, setting `diskController: "helios"` (or passing a `.raw` image, or a `.zip` containing one `.raw` entry,
in `disks`) fits the [`HeliosController`](../src/Retrocore.Machines.Sol/HeliosController.cs) at ports `$F0`–`$F7` with
PerSci 270 8-inch dual-drive units (`helios0`, `helios1`, ...; even/odd unit pairs share one voice-coil carriage).
Transfers use 8080A `HOLD` DMA in ~12-byte bursts, missing-second-clock `$FE` (`RMC`) sync marks, 13-byte headers,
variable data blocks up to 4,095 bytes spanning hard sectors, and hardware CRC-16/CCITT (`$1021`, preset `$FFFF`).
`IN $F0` triggers/renews the 1-second head-load one-shot (`U15`) with a 40 ms settle timer; `OUT $F5` clears the `U33`
status latches (`TC`, `ABORT`, `CRC_ERR`, `CRC_CHK`) and `OUT $F1` releases `POC*` (`U39`). Launch with `personality: "bootload"`
and a PTDOS 1.5 diskette to boot from `BOOTLOAD`.

The Sol-10 has no S-100 expansion slots and refuses `diskController` or `disks`.

## Not emulated yet

All planned Phase 0–8 hardware features (including the North Star MDS-A, MDS-A-D, and Helios II disk systems) are
emulated. Optional future items (alternate clock divisors, VDM-1 display card, BASIC dialects) are tracked in
[docs/backlog/Sol20.md](backlog/Sol20.md).

## Documents

- *Sol Systems Manual*, 730000, 4th printing (Processor Technology, Feb 1978) — `SOLSM78`
- *Helios II Disk Memory System Manual*, 730009, 2nd printing (Processor Technology, Mar 1978) — `HELIOS78`
- *SOLOS/CUTER User's Manual* (Software Technology, 1977) — `SOLOSUM77`
- *CUTS Computer Users' Tape System Assembly and Test Instructions* (Processor Technology, 1977) — `CUTS77`
