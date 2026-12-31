# Breakpoints

The Retrocore debugger supports every kind of breakpoint VS Code's **Breakpoints** view offers. Each can have a
condition, a hit count and a log message (though VS Code's UI does not offer **Edit Log Message** on data
breakpoints). The debugger counts each breakpoint's hits and shows them in the breakpoint's hover. All of this
works across Retrocore's emulated machines—in your assembly code, on BASIC and Pascal threads, and in the SDK's system
and ROM sources.

| Kind | Set it | Stops when |
| --- | --- | --- |
| Source | The editor's gutter (F9), Shift+F9 for a later BASIC statement on a line, or `breakpoints` in a launch configuration | The PC reaches the line's code in a module that applies there (a line in a macro body stops in every expansion), or BASIC starts that statement. |
| Function | **+** in the Breakpoints view: a label or an address expression, such as `DISPLAY_CHAR`, `$C600` or `COUT+3`, which may use a name from the hints file; or the gutter of Retrocore Memory's listing (F9), which names the address, such as `$6000` or `aux:$0400` | The PC reaches that address, from any code, or only while the CPU runs the named bank's code there. |
| Scanline (Apple II, Apple III) | The **Video beam reaches a scanline** checkbox in the Breakpoints view, with **Edit Condition** for the positions; or **+** with a name such as `scanline 192:0` | The video beam reaches that scanline and column, between any two cycles. See [Scanline breakpoints](#scanline-breakpoints). |
| SOS call (Apple III) | **+** with a name such as `sos OPEN`, `sos $C8`, or `sos` for every call | A program is about to make that SOS call. See [SOS call breakpoints](#sos-call-breakpoints). |
| Toolbox or GS/OS call (Apple IIgs) | **+** with a name such as `tool NewWindow`, `tool $090E`, `gsos Open` or `gsos $2010`, or `tool` or `gsos` for every call | A program is about to make that call. See [Toolbox and GS/OS call breakpoints](#toolbox-and-gsos-call-breakpoints). |
| Trap (Macintosh) | **+** with a name such as `trap GetNextEvent`, `trap $A970`, or `trap` for every one | A program, or the ROM, is about to run that trap word. See [Trap breakpoints](#trap-breakpoints). |
| TOS call (Atari ST) | **+** with a name such as `gemdos Fopen`, `bios Bconout`, `xbios $05`, `aes form_alert`, `vdi v_gtext` or `linea Show Mouse`, or the first word alone for every call | A program, or the ROM, is about to make that call. See [TOS call breakpoints](#tos-call-breakpoints). |
| Pascal (Apple II, Apple III, TI-99/4A with the P-Code card) | **+** with a name such as `pascal HELLO.2`, `pascal HELLO.2+$0D` or, on the Apples, `pascal 1.2` | The Pascal interpreter is about to run that p-code of the procedure, on the Pascal thread. See [Pascal breakpoints](Pascal.md#pascal-breakpoints). |
| Instruction | The gutter of the **Disassembly** view (**Open Disassembly View** from the call stack or the editor's context menu) | The PC reaches that instruction. |
| **Data** | **Break on Value Read / Change / Access** on a memory variable or a watch expression, **Break on Value Change** on a BASIC variable or array element, or **Add Data Breakpoint at Address** in the Breakpoints view | The CPU reads or writes the watched bytes or Z80 / 8080 / 8085 I/O port (stopping after the instruction), or a BASIC statement changes the watched variable. |
| Exception | The checkboxes in the Breakpoints view | See [Exception filters](#exception-filters). |

## Exception filters

The Breakpoints view lists these checkboxes. Each one's hover says what it stops at.

| Checkbox | Machines | Default | Stops |
| --- | --- | --- | --- |
| **Machine reset** | all | on | As the machine powers on, at the reset handler's first instruction, or at a loaded program's entry. Then at each reset: RESET on the Apple II stops at the reset vector's handler (`RESET`, or DOS's handler once booted), and the Model I's reset button at its non-maskable interrupt's handler, `NMI` at `$0066`. A BASIC file's launch boots past reset during the launch, so it stops only at later resets. With `stopOnEntry`, the entry stop is the power-on stop. |
| **BRK instructions** | 6502 machines | on (`off` on BBC Micro) | Before a 6502 `BRK` runs. On the BBC Micro, where the MOS, BASIC and filing systems raise errors with `BRK`, it starts off. On the Apple III, it stops only before a `BRK` that SOS would refuse as a call, and before SOS's debug call: see [SOS call breakpoints](#sos-call-breakpoints). |
| **Video beam reaches a scanline** | Apple II, Apple III | off | See [Scanline breakpoints](#scanline-breakpoints). |
| **Routine broke its Keeps: promise** | all | off | Where a call returns having changed something its routine's `;; Keeps:` comment says it keeps. Listed when a source has such a comment and `checkContracts` is not `off`. |
| **BASIC program start** | machines with BASIC filters | on | On the BASIC thread, at the first statement each `RUN` runs, and where `CONT` resumes. A BASIC file's launch stops on its first statement as its entry instead. |
| **BASIC errors** | machines with BASIC filters | on | At the statement that fails, when no ONERR GOTO, ON ERROR GOTO or TRAP will take the error. |
| **Handled BASIC errors** | machines with BASIC filters | off | Also when an error handler will take the error. |
| **BASIC program end** | machines with BASIC filters | off | At STOP, END, the end of the program, and Ctrl-C or BREAK. |

A breakpoint at the same instruction or statement as one of these stops there once, as the breakpoint.

## Conditions, hit counts and logpoints

Right-click a breakpoint and choose **Edit Condition**, **Edit Hit Count** or **Edit Log Message**.
Function and instruction breakpoints can be edited the same way in the Breakpoints view, and data breakpoints
offer **Edit Condition** and **Edit Hit Count** there.

- **Condition.** An expression in the debugger's expression syntax (or a BASIC expression on a BASIC breakpoint),
  the same one that evaluate and hover use,
  such as `A == $0D`, `[COUNT] > 3` or `HL >= SCREEN && B != 0`. The breakpoint does nothing while its condition
  is zero. A condition that cannot be evaluated, for instance because it names an unknown label, stops and says
  why.
- **Hit count.** A hit is a time the breakpoint is reached with its condition true. The hit count decides which
  hits stop:

  | Hit count | Stops on |
  | --- | --- |
  | `N` or `=N` | the Nth hit only |
  | `>N`, `>=N` | hits after the Nth, or from the Nth on |
  | `<N`, `<=N` | hits before the Nth, or up to the Nth |
  | `%N` | every Nth hit |

  A hit count in any other form leaves the breakpoint unverified, with a message saying so.
- **Log message.** A logpoint writes its message to the Debug Console, with a link to its line, instead of
  stopping, but only on the hits its condition and hit count let through. `{expression}` puts a value in the
  message, in hex like `$1F`. `{expression,d}` shows it in decimal, `,x` as bare hex, `,b` as binary and `,c` as
  an ASCII character. `{{` and `}}` are literal braces. For example, `char {A,c} at {HL}`. On the Apple III,
  `{sos}` describes the SOS call about to be made, such as `OPEN ".CONSOLE"`; on the Apple IIgs, `{tool}` and
  `{gsos}` do the same for the Toolbox and GS/OS, on the Macintosh `{trap}` for a trap, and on the Atari ST
  `{gemdos}`, `{bios}`, `{xbios}`, `{aes}`, `{vdi}` and `{linea}` for TOS's calls. A placeholder that cannot be
  evaluated shows the error in its place. A data breakpoint's log message ends with the access it saw.

  Logpoints write at most 100 lines a second between them, so one in a loop cannot flood the Debug Console. The
  lines past the limit are counted, and a line such as `Retrocore dropped 18 logpoint lines` reports them when
  the second ends or the machine stops. `logpointLimit` in the launch configuration changes the limit, and 0
  lifts it.

Expressions read registers, labels (with `scope::name` for scoped labels), numbers (`$1F`, `0x1F`, `31`),
memory (`[address]` for a byte, `[address].w` for a word and `[address].l` for a long, four bytes, in the CPU's
byte order: low byte first, but high byte first on the big-endian ones, such as the 6809, the 68000 and the TMS 9900),
and C's arithmetic, comparison and logical operators. An address must be one the CPU has, such as $0-$FFFF on a 16-bit
CPU, as a breakpoint's must. Reading memory has no side effects, so a condition never triggers a soft switch.

## Hit counts

Every breakpoint counts its hits from when it is set. The hover on a breakpoint shows them ("Hit 3 times"),
updated at each stop and while the machine runs. Setting the breakpoint's condition or hit count again keeps its
count; launching starts every count over.

The Breakpoints view's title bar has two more buttons while a Retrocore session runs:

- **Retrocore: Show Breakpoint Hit Counts** lists every breakpoint with its hits, condition, hit count and log
  message, and opens a source breakpoint's line when you pick it;
- **Retrocore: Reset Breakpoint Hit Counts** sets every count to zero.

## Data breakpoints

What a data breakpoint watches depends on where it is set:

| From | Watches |
| --- | --- |
| A byte in the Variables view's memory scope (zero page on 6502 machines, direct page on the 6809, or the `$4000-$40FF` communication region on the Model I) | that byte |
| A watch expression `[address]`, `[address].w` or `[address].l` | the byte, or each byte of the word or long |
| A local variable of a [BCPL program's](AltoBcpl.md), in the Variables view or as a watch | its word |
| A watch expression that is a label, such as `COUNT` | the byte at the label |
| A watch expression `port N` (Z80 and 8080/8085 machines) | I/O port N |
| A watch expression `[bank:$0400]`, or `bank:$0400` at an address (machines with banked memory) | the byte in that memory bank, only when the access reaches it ([Memory.md](Memory.md)) |
| A variable or array element on the BASIC thread | its BASIC value, checked after each statement even if the variable moves in memory |
| **Add Data Breakpoint at Address** | the bytes it asks for, from an address expression |

Registers cannot be watched.

**Break on Value Change** stops on writes (or when a BASIC variable's value changes), **Break on Value Read** on
reads, and **Break on Value Access** on both. A memory write stops even when it writes the value already there,
since a write to a soft switch or video memory matters either way. Every bus access counts, including the 6502's
dummy reads and the second write of a read-modify-write instruction, but not opcode fetches, nor the accesses
that the Apple IIgs makes of the 65C816's internal clocks. The stop's
description says what was read or written and where, such as `Wrote $41 to $3C05.`, and the exception peek in
the editor shows it. A port below `$100` matches whatever the CPU drives on the address bus's high byte, as
8-bit port decoders inspect only the low byte. On the Lisa's, the Macintosh's and the Atari ST's 68000 a data breakpoint
can watch any of its 16M, such as `$FC8001`, and a word cycle matches a watch on either of its bytes, naming both and
the word: `Wrote $0900 to $FC8000-$FC8001.` The TI-99/4A's TMS 9900 also moves words. A byte instruction there matches
only its own byte, a watch on a workspace register's address sees the register used, and most instructions that write
memory read it first, `MOV` included, so a watch for reads stops there too.

A data breakpoint hit by an instruction that never finishes does not stop. A reset that resets the CPU, as on most
machines, cuts the instruction short and drops its hits, though the reset sequence's own reads, such as its
vector's, can stop where it reaches its handler; the Model I's and Model III's reset is a non-maskable
interrupt, taken once the instruction finishes, so its hits stop then. Removing a data breakpoint, making it
invalid, or changing its access type, which makes it a new breakpoint, while stopped part way through an
instruction drops its hit; a changed condition is checked when the instruction finishes. On a machine with a
SoftCard, a data breakpoint stops on the thread of the CPU that made the access, the Apple's or the Z80's, once that
CPU's instruction finishes, even when it finishes beside the other CPU after a handoff of the bus; a Z80 instruction
that a reset starts over, or whose card is taken out or replaced, never finishes.

## Scanline breakpoints

On the Apple II family and the Apple III the Breakpoints view always lists **Video beam reaches a scanline**. Ticked, it
stops when the video beam reaches a scanline and column, every frame, between any two cycles: mid-instruction if need
be. Without a condition it stops at 192:0, where vertical blanking starts. Right-click it and choose **Edit Condition**
to pick the positions, as `scanline:column` with scanlines 0-261 (0-262 on the Apple III Plus) and columns 0-64, such as
`100:25`, or several separated by commas, such as `0:25, 192:0`. An interlaced Plus reaches 262 every
other frame. A condition that does not read leaves the checkbox unverified, saying why. The stop's description names the
position, such as `The video beam reached scanline 192, column 0.`

On the Apple II, visible fetches run from column 25 to 64 on scanlines 0 to 191. The Apple III's lines start with their
visible part, columns 0 to 39. Its 6502 cycles last half a column or one and are not in step with the columns, so it
stops at the first cycle that starts once the beam has reached the column.

For a position with its own hit count, condition or log message, add a function breakpoint (**+**) named
`scanline S:C`, `scanline S` (column 0) or `scanline vbl` (192:0); each is its own entry in the view. Other
machines do not expose scanline breakpoints yet, so they list no such checkbox, and a `scanline` function
breakpoint there stays unverified.

## SOS call breakpoints

An Apple III program calls SOS with `BRK`, then the call's number and its parameter list's address. A function
breakpoint (**+**) named `sos` and a call, by the SOS Reference Manual's name or by number, such as `sos OPEN`,
`sos get file info` or `sos $C8`, stops before the program makes that call; `sos` alone stops before every call.
The stop's description names the call, such as `SOS call OPEN ($C8) at $2077.` A name that is not a call leaves
the breakpoint unverified, saying why, and on another machine it stays unverified.

With a log message it traces calls instead of stopping. `{sos}` in the message describes the call with its main
parameters, read as SOS will read them: pathnames and device names, `ref_num`s, device numbers, and the byte
counts of reads and writes. For example, `sos` with the message `{sos} from {PC}` writes lines such as:

```text
OPEN ".D1/SOS.INTERP" from $2077
READ ref 1, 61704 bytes from $209A
GET_DEV_NUM ".CONSOLE" from $84FA
D_CONTROL device 8, code 2 from $8703
```

A call's result is not known until it returns, so the line cannot show it. The logpoint limit applies, and
`logpointLimit: 0` keeps every line of a busy trace.

The **BRK instructions** checkbox stops at the BRKs that are not calls: those SOS would refuse, such as `BRK $00`
from running into empty memory, or one made with zero page anywhere but `$1A00`, as in SOS itself or before it
has loaded. It also stops at SOS's debug call, `BRK $FE`, which a program makes to be stopped.

## Toolbox and GS/OS call breakpoints

An Apple IIgs program calls the Toolbox with the call's number in X and a `JSL` to the tool dispatcher at `$E10000`
or `$E10004`. It calls GS/OS with a `JSL $E100A8` that the call's number and its parameter block's address follow, or
with both on the stack and a `JSL $E100B0`. A function breakpoint named `tool` or `gsos` and a call, by Apple's name or
by number, such as `tool NewWindow`, `tool $090E`, `gsos Open` or `gsos $2010`, stops at that `JSL`; `tool` or `gsos`
alone stops at every one. The stop's description names the call, such as
`Toolbox call SyncADBReceive ($0E09) at $002007.`

- A Toolbox call's number is the function times 256, plus the tool set. A number that has no name works as well. A
  name's case, spaces and underscores make no difference.
- `gsos Open` is GS/OS's own call, `$2010`. A call as ProDOS 16 took it is another, `gsos ProDOS 16 OPEN` or
  `gsos $0010`.
- With a log message, `{tool}` writes a Toolbox call's name, and `{gsos}` a GS/OS call with its main parameters, such
  as `Open ":HARD.DISK:NOTES"` or `Read ref 1, 512 bytes`. A ProDOS 16 one has its name alone.

On other machines `tool` and `gsos` are labels like any other.

## Trap breakpoints

A Macintosh program calls the Toolbox and the Operating System with a trap word, `$A000` to `$AFFF`. A function
breakpoint named `trap` and a call, by its macro's name in *Inside Macintosh* (not Pascal's, where that differs) or
by its word, such as `trap GetNextEvent` or `trap $A970`, stops before that word runs, in a program or in the ROM;
`trap` alone stops before every one. The stop's description names the call, such as
`Macintosh call TickCount ($A975) at $010006.`

- The flags in a word make no difference: `trap NewHandle` stops at `_NewHandle` and at `_NewHandle ,SYS,CLEAR`. A
  name's case and its underscore make none either.
- A call whose flag makes it another has that one's name: `trap HOpen` stops at the hierarchical file system's `_HOpen`,
  and `trap Open` only at `_Open`.
- A word that has no name works by its number. A word that is the operand of another instruction is no call, and a call
  made through the address of its routine isn't seen.
- With a log message, `{trap}` writes the call's name, and for the ones that open, read and write files, call drivers,
  take a new block of the heap, load a code segment or get a resource by its number or name, its main parameters, such
  as `Open "System"`, `Read ref 2, 512 bytes`, `NewHandle 300 bytes` or `GetResource 'CODE' 1`.

On other machines `trap` is a label like any other.

## TOS call breakpoints

A program on the Atari ST calls TOS with a `TRAP` instruction or a Line-A word. A function breakpoint named for the part
of TOS and a call, by the name in Atari's manuals or by its number, stops before the instruction runs, in a program or
in the ROM; the part's name alone stops before every one of its calls. The stop's description names the call, such as
`GEMDOS call Cconws ($09) at $01000C.`

| Name | Calls | How | Example |
| --- | --- | --- | --- |
| `gemdos` | GEMDOS | `TRAP #1` | `gemdos Fopen`, `gemdos $3D` |
| `aes` | GEM's AES | `TRAP #2` with `$C8` in D0 | `aes form_alert`, `aes $34` |
| `vdi` | GEM's VDI | `TRAP #2` with `$73` in D0 | `vdi v_gtext`, `vdi $08` |
| `bios` | The BIOS | `TRAP #13` | `bios Bconout`, `bios $03` |
| `xbios` | The XBIOS | `TRAP #14` | `xbios Setscreen`, `xbios $05` |
| `linea` | Line-A | The words `$A000` to `$A00F` | `linea Show Mouse`, `linea $A009` |

- A name's case, spaces and underscores make no difference.
- The VDI's escapes and drawing primitives share the opcodes `$05` and `$0B`, so their numbers here have the function's
  identifier in front: `v_curhome`, escape 8, is `$0805`, and `v_bar`, primitive 1, is `$010B`.
- With a log message, `{gemdos}` and the others write the call's name, and for many its main parameters, such as
  `Fopen "DESKTOP.INF", mode 0`, `Rwabs read 2 from sector 11, drive A` or `form_alert "[1][Disk full][OK]"`.
- The call stack names a call after the routine it reached, as `(Cconws)`.

On other machines these names are labels like any other.

## Stepping

Stepping stops at breakpoints that are hit in the code it runs, so stepping over a `JSR` or `CALL` stops at a
breakpoint inside the routine. A step that ends on a breakpoint stops as a breakpoint: the hit counts, and the
breakpoint's condition, hit count and log message apply. The Disassembly view steps by instruction: step over
runs a call to its return, step into runs one instruction, and step out returns from the current routine.

A step that puts the CPU into a wait for an interrupt, in `HALT`, `HLT`, `WAI`, `SYNC` or `CWAI` or a routine that
waits, stops at the wait without running the instruction after it, as the wait may never end; so does one on a Model
100 that switches itself off, which waits for power. A step that starts in a wait runs until the wait ends, and then
as it would have; a breakpoint on the instruction after the wait is checked once the CPU goes on to it, not while it
waits. A step that has not finished within 1,000,000 instructions and waiting cycles pauses where it is; stepping
or continuing goes on.

Step over and step out follow the calls each CPU makes, and step out ends once its caller's return address is popped,
wherever that returns: the address after the call, past it when the routine skips inline data, or an address the routine
rewrote. Loading the stack pointer, to switch stacks or to make room for locals, ends no call: a caller whose frame the
new stack pointer has moved past is suspended, shown so in the call stack, and comes back when the stack pointer does,
so stepping over CP/M's `CALL 5` waits for BDOS to return on its own stack. A step out whose caller is lost (its stack
reused while it was suspended, abandoned when an outer call returned, a 6502 stack page that wraps, or more than 4,096
calls) stops there and says so. A step out, or a step over a call, whose call never comes back, as when it switches to
another task's stack, runs until that stack is reused or the step's budget pauses it. An Alto's calls leave nothing on
a stack, so there a call ends when a jump lands at its return address, and is lost when the same call is made again.

Calls are followed from the instructions the CPU fetched and the interrupts it took, so a call made another way, such as
a Z80 `PUSH` and `JP` or a 6502 `PHA`, `PHA` and `RTS`, is not one. A caller whose stack is out of use is suspended
when the machine names its stacks, as the Apple II's main and auxiliary ones and the Apple III's are; elsewhere, a bank
switch that maps a suspended caller's stack away loses it, as its return address no longer reads back.

A device that holds the CPU for a while, as a disk controller's HALT or the VIC-II's bus requests do, lets it go in
its own time, and a step waits for the hold to end; a breakpoint where the hold ends is checked first. A step that
starts while the CPU is held then runs the held instruction; one that meets a hold on the way is judged where the
hold ends, as at any instruction. A hold that lasts five seconds of the machine's time pauses the step; stepping or
continuing goes on. An Alto's emulated instructions wait for Mesa's byte codes the same way.

On a machine with a SoftCard, the Apple's 6502 and the Z80 share the bus, and only one has it at a time. A step of the
CPU without the bus waits for the other to give it back, as for a device's hold: the other CPU runs, its breakpoints
stop the step, and five seconds of the machine's time without the bus pauses the step. A CPU that runs beside the
other while a handoff finishes, as the 6502 does while the Z80 completes the instruction that gave the bus back, ends
its step after its own instruction, even a one-cycle 65C02 `NOP`, and a later step of the other CPU finishes that
interrupted instruction without running it again; a breakpoint where that instruction ends stops the step, once. A
step of a Z80 halted without the bus stops at once, since nothing can wake it until it has the bus, unless the card
starts it over when it next has the bus, as after the Apple's RESET: then the step waits for the bus as above.

Continuing or stepping from a breakpoint moves on without stopping at it again. A data breakpoint, or a scanline
breakpoint, stops between instructions, before the next instruction's breakpoints are checked; continuing
from there checks them first, so a breakpoint on that instruction stops at once.

## Breakpoints in a memory bank

On machines with banked memory (such as the Apple II family, the Apple III, and the Kaypros) a function or
instruction breakpoint can name a memory bank ([Memory.md](Memory.md)), such as `bank1:$D000`, `aux:MOVE_DOWN`
(on the IIe), `system:$A000` (on the Apple III), or `rom:$FA62`. It stops only while the CPU runs that bank's code at
the address, so `bank1:$D000` does not stop while ROM or bank 2 is mapped there. Source breakpoints already apply only
where their module's memory is mapped.

## The Disassembly view

The Disassembly view decodes memory as it is mapped now, without side effects. Each instruction shows its
bytes, the label at its address, and the source line it came from, from your program or the SDK's ROM sources.
A byte that does not start an instruction shows as `.byte`. Scrolling up decodes backward from the earliest
start that lands on the instructions already shown.

For W65C816 mapped program memory, a byte offset first selects a program bank. An instruction's operand bytes can
wrap within that bank, but the listing does not continue through the seam. The debugger uses live E, M and X at a
stopped instruction boundary at PC, and follows them from there as `REP`, `SEP`, and `CLC` or `SEC` with `XCE` change
them, taking a routine to return with the widths it was called with. In native mode they
are unknown after a `PLP`, and always after an instruction that never goes on to the next. It does not infer a start from an instruction of unknown width or guess
earlier starts; unavailable rows are marked invalid. On the Apple IIgs a `JSL` shows the Toolbox or GS/OS call it makes
or the firmware vector it goes through, such as `JSL $E10000 ; tool NewWindow`. A Toolbox call's number is known from X
at PC, or from an `LDX` of a constant just before; that of a GS/OS call through the stack, only at PC. Named
storage banks are not disassembled. See [Retrocore Memory](Memory.md) for what the banked inspector supports.

## The debug protocol

The debugger answers the standard DAP requests: `setBreakpoints`, `setFunctionBreakpoints`,
`setInstructionBreakpoints`, `dataBreakpointInfo`, `setDataBreakpoints`, `setExceptionBreakpoints`,
`exceptionInfo` and `disassemble`, with `granularity` on the step requests. At launch it sends a
`capabilities` event with the launched machine's exception filters and `supportsDataBreakpointBytes`. Hit
counts go out as `breakpoint` events with the reason `changed`, whose `message` holds the count.

`dataBreakpointInfo` returns data ids `mem:ADDR:LENGTH`, `bank:BANK:ADDR:LENGTH`, `port:PORT:1` (with the
address in hex) and `basic:NAME` for BASIC variables and array elements. They stay valid across sessions, so
VS Code keeps data breakpoints between launches.

`retro/breakpoints` lists every breakpoint:

```json
{
  "breakpoints": [
    {
      "id": 1, "kind": "function breakpoint", "location": "DISPLAY_CHAR ($0033)",
      "path": null, "line": null, "address": "0x0033",
      "verified": true, "hits": 2, "condition": null, "hitCondition": "2", "logMessage": null, "message": null
    }
  ]
}
```

`{ "reset": true }` sets every count to zero first.

## Testing

`node tools/Test-Breakpoints.mjs` checks every kind on the Model I's Z80 sample and needs nothing external.
It covers hit counts and their events, malformed hit counts, conditions, logpoints, function, instruction and
data breakpoints, the disassembly, instruction stepping, a step stopping inside a call, and a failing
condition. The extension's editor test sets a function breakpoint with a hit count through VS Code's API and
reads its hits.
