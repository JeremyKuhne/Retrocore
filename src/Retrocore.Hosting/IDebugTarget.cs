// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A launched machine as the debugger sees it: memory, the CPU, the calls in progress, and the machine's own
///  views and requests.
/// </summary>
/// <remarks>
///  <para>
///   The session holds everything that is the same on every machine, such as breakpoints, source stepping,
///   cycle counts and contracts; a target holds what depends on the CPU or the machine.
///  </para>
/// </remarks>
internal interface IDebugTarget : IDebugMemory
{
    /// <summary>
    ///  Gets the name of the debugger's one thread, such as "IIe CPU".
    /// </summary>
    string ThreadName { get; }

    /// <summary>
    ///  Gets a second CPU's view of the machine, such as the Z80 SoftCard's, shown as its own thread; null when the
    ///  machine has none. It shares the machine and memory, and runs only while it has the bus.
    /// </summary>
    IDebugTarget? Coprocessor => null;

    /// <summary>
    ///  Gets the machine's own CPU's view, which <c>cpu:</c> names in expressions: this one, except for a
    ///  coprocessor's, such as the SoftCard's Z80, whose is the machine it sits in.
    /// </summary>
    IDebugTarget Machine => this;

    /// <summary>
    ///  Gets whether <see cref="Coprocessor"/> has the bus now, so its instructions are the ones running.
    /// </summary>
    bool CoprocessorActive => false;

    /// <summary>
    ///  Gets the CPU's name as <c>.cpu</c> gives it, for assembling a launched source.
    /// </summary>
    string Cpu { get; }

    /// <summary>
    ///  Gets the CPU's instruction set, for the disassembly view.
    /// </summary>
    InstructionSet InstructionSet { get; }

    /// <summary>
    ///  Gets whether the CPU has a separate I/O space, so a data breakpoint can watch its ports.
    /// </summary>
    bool HasPorts => false;

    /// <summary>
    ///  Gets the CPU's registers and flags by name.
    /// </summary>
    DebugRegisters Registers { get; }

    /// <summary>
    ///  Gets the bus cycle the last <see cref="StepCycle"/> ran, for data breakpoints.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets the CPU's registers now.
    /// </summary>
    DebugFrame Frame { get; }

    /// <summary>
    ///  Gets or sets the program counter.
    /// </summary>
    uint ProgramCounter { get; set; }

    /// <summary>
    ///  Gets the stack pointer, as <see cref="Frame"/> has it, without reading the other registers.
    /// </summary>
    int StackPointer => Frame.StackPointer;

    /// <summary>
    ///  Gets whether the CPU is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the CPU has left an instruction boundary for an interrupt's response rather than the
    ///  instruction there, which runs once the handler returns. Read on the first cycle after the boundary.
    /// </summary>
    bool IsTakingInterrupt => false;

    /// <summary>
    ///  Gets the bits of <see cref="DebugFrame.StackPointer"/> the stack wraps within: $FFFF for a 16-bit stack
    ///  pointer.
    /// </summary>
    int StackMask => 0xFFFF;

    /// <summary>
    ///  Gets the most steps (<see cref="StepCycle"/>) an instruction, or an interrupt's response, takes: 64 covers an
    ///  8-bit CPU's longest with its waits, and a 68000's are longer.
    /// </summary>
    int InstructionSteps => 64;

    /// <summary>
    ///  Gets whether an instruction has started and not finished, as opposed to an interrupt's response.
    /// </summary>
    bool InInstruction { get; }

    /// <summary>
    ///  Gets whether the CPU idles between instructions for as long as something outside it decides, such as a 6809
    ///  held by HALT or waiting in <c>SYNC</c>; it is then not at an instruction boundary until it goes on. A halted
    ///  Z80 is at one, the instruction after its <c>HALT</c>, between the refresh fetches it runs as it waits.
    /// </summary>
    bool IsIdle => false;

    /// <summary>
    ///  Gets whether the CPU idles waiting for an interrupt or for power, as in <c>HALT</c>, <c>HLT</c>, <c>WAI</c>,
    ///  <c>SYNC</c> or <c>CWAI</c>, rather than held by a device. A step that enters the wait stops there, as the wait
    ///  may never end, and stepping and continuing check no breakpoint at the PC while the CPU waits, even a halted
    ///  Z80's at its boundary.
    /// </summary>
    bool IsWaiting => IsIdle;

    /// <summary>
    ///  Gets whether a device holds the CPU part way through an instruction or at its opcode fetch, as a Z80's WAIT
    ///  line or the VIC-II's RDY does, for as long as the device decides. The instruction goes on once the device lets
    ///  go.
    /// </summary>
    bool IsHeld => false;

    /// <summary>
    ///  Gets the cycles run since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Gets the machine's clock, which the clock members below read by default.
    /// </summary>
    IMachineClock Clock { get; }

    /// <summary>
    ///  Gets the machine's memory as the debugger inspects it, which <see cref="KindAt"/> and
    ///  <see cref="KindOf"/> read by default.
    /// </summary>
    IMemoryInspection MemoryInspection { get; }

    /// <summary>
    ///  Gets the reference cycle rate for cycle-based defaults and throughput, not elapsed-time pacing.
    /// </summary>
    int ClockHertz => Clock.ReferenceHertz;

    /// <summary>
    ///  Gets elapsed machine ticks for real-time pacing, independently of debugger cycle counts; a reset keeps them.
    /// </summary>
    ulong MachineTicks => Clock.Ticks;

    /// <summary>
    ///  Gets machine ticks per second. Variable CPU speeds must accumulate time at this fixed rate.
    /// </summary>
    double MachineHertz => Clock.TicksPerSecond.Hertz;

    /// <summary>
    ///  Gets whether machine time has a separate counter from debugger cycles.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Different rates imply separate clocks, but a target whose counters diverge at the same rate must say so.
    ///  </para>
    /// </remarks>
    bool HasOwnMachineClock => MachineHertz != ClockHertz;

    /// <summary>
    ///  Estimates how many CPU cycles fit in a number of machine ticks, as for <see cref="RunCycles"/>: at least one,
    ///  as a cycle cannot be split, and at most <paramref name="maximum"/>.
    /// </summary>
    /// <param name="ticks">The machine ticks left.</param>
    /// <param name="maximum">The most cycles wanted.</param>
    /// <returns>The cycles.</returns>
    int CyclesWithin(ulong ticks, int maximum) => Clock.CyclesWithin(ticks, maximum);

    /// <summary>
    ///  Runs up to a cycle limit without tracking towards a machine-tick budget. The default uses
    ///  <see cref="CyclesWithin"/> to estimate the batch; a target can override it to stop at the budget.
    /// </summary>
    /// <param name="ticks">The machine ticks available; at least one cycle runs.</param>
    /// <param name="maximum">The maximum cycles to run, at least one.</param>
    void RunWithinMachineTicks(ulong ticks, int maximum) => RunCycles(CyclesWithin(ticks, maximum));

    /// <summary>
    ///  Gets whether running may outpace the machine's clock now, such as while a tape loads.
    /// </summary>
    bool Accelerated { get; }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    IDebugCallStack CallStack { get; }

    /// <summary>
    ///  Gets where a launched program loads when the launch gives no address.
    /// </summary>
    int DefaultLoadAddress { get; }

    /// <summary>
    ///  Gets the memory area a launched program and its source map live in.
    /// </summary>
    Enum ProgramArea { get; }

    /// <summary>
    ///  Gets the name a routine's documentation uses for this machine's model in conditional sections.
    /// </summary>
    string ContractModel { get; }

    /// <summary>
    ///  Gets the registers a routine's <c>Uses:</c> section accounts for.
    /// </summary>
    IReadOnlyList<string> UsedRegisters { get; }

    /// <summary>
    ///  Gets the block of memory the variables view lists beside the registers, such as the 6502's zero page.
    /// </summary>
    (string Name, ushort Start, int Length) MemoryScope { get; }

    /// <summary>
    ///  Gets the named parts of the address space, such as the zero page, the text pages and the I/O space, which
    ///  Retrocore Memory's inspector names; the memory scope alone on a machine that names no others.
    /// </summary>
    IReadOnlyList<DebugRegion> Regions => [new(MemoryScope.Name, MemoryScope.Start, MemoryScope.Length, "ram")];

    /// <summary>
    ///  Gets what the CPU reads at an address now, as the machine's <see cref="MemoryInspection"/> says: the video's
    ///  own memory, or its kind.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns><c>ram</c>, <c>rom</c>, <c>io</c>, <c>video</c> or <c>none</c>.</returns>
    string KindAt(uint address)
    {
        IMemoryInspection memory = MemoryInspection;
        return KindName(memory.KindAt(address), memory.IsVideo(memory.ReadArea(address)));
    }

    /// <summary>
    ///  Gets what an area of the machine's memory holds, as <see cref="KindAt"/> names it, wherever the area is mapped.
    /// </summary>
    /// <param name="area">The area, such as one of <see cref="DebugMemoryBank.Areas"/>.</param>
    /// <returns><c>ram</c>, <c>rom</c>, <c>io</c>, <c>video</c> or <c>none</c>.</returns>
    string KindOf(Enum area) => KindName(MemoryInspection.KindOf(area), MemoryInspection.IsVideo(area));

    /// <summary>
    ///  Names a kind of memory as <see cref="KindAt"/> gives it.
    /// </summary>
    /// <param name="kind">The kind.</param>
    /// <param name="video">Whether it is the video's own memory, which is named so whatever its kind.</param>
    /// <returns><c>ram</c>, <c>rom</c>, <c>io</c>, <c>video</c> or <c>none</c>.</returns>
    static string KindName(MemoryKind kind, bool video) => video ? "video" : kind switch
    {
        MemoryKind.Ram => "ram",
        MemoryKind.Rom => "rom",
        MemoryKind.Io => "io",
        _ => "none"
    };

    /// <summary>
    ///  Gets the storage memory references can name directly, whatever the memory map, such as the IIe's
    ///  auxiliary RAM; none on a machine whose addresses each have one home.
    /// </summary>
    IReadOnlyList<DebugMemoryBank> Banks => [];

    /// <summary>
    ///  Gets the chips whose registers the Variables view lists under Chips, such as the 64's VIC-II, SID and CIAs;
    ///  none on most machines.
    /// </summary>
    IReadOnlyList<DebugChip> Chips => [];

    /// <summary>
    ///  Gets the largest code <see cref="Key"/> takes: 127, ASCII, on most machines; 255 where keys send codes with
    ///  bit 7 set, as the Kaypro's cursor keys do.
    /// </summary>
    int MaximumKey => 127;

    /// <summary>
    ///  Reads a byte of BASIC's memory: what the CPU reads, except on a machine whose BASIC lives in RAM a ROM can be
    ///  banked over, as the Kaypro's does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte BasicPeek(ushort address) => Peek(address);

    /// <summary>
    ///  Writes a byte of BASIC's memory, as <see cref="BasicPeek"/> reads it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void BasicPoke(ushort address, byte value) => Poke(address, value);

    /// <summary>
    ///  Gets the machine's BASIC, or null when it has none the debugger knows.
    /// </summary>
    BasicDialect? Basic => null;

    /// <summary>
    ///  Gets whether the debugger has the source of the BASIC this machine runs, or will load from its disk, which a
    ///  basic launch needs to find BASIC's prompt.
    /// </summary>
    bool HasBasicSource => BasicRom is not null;

    /// <summary>
    ///  Gets how long, in the machine's time, a basic launch waits for BASIC's prompt after power-on.
    /// </summary>
    double BasicBootSeconds => 10;

    /// <summary>
    ///  Gets whether a basic launch presses RETURN once a second on the way to BASIC's prompt, as the Model I's
    ///  MEMORY SIZE? needs.
    /// </summary>
    bool PressesReturnForPrompt => true;

    /// <summary>
    ///  Gets the BASIC ROM's statement dispatch and command loop, or null when the SDK's source of the running ROM
    ///  was not assembled.
    /// </summary>
    BasicRom? BasicRom => null;

    /// <summary>
    ///  Gets whether BASIC's code is in memory now, so <see cref="BasicRom"/>'s addresses are BASIC's: always, but on a
    ///  machine whose BASIC is a paged ROM, as the BBC Micro's is, only while it is paged in, and on one whose ROM runs
    ///  other programs, as the Model 100's does, only while BASIC is the program running.
    /// </summary>
    bool BasicPagedIn => true;

    /// <summary>
    ///  Gets whether <see cref="BasicRom"/> is given only while the interpreter's code is in memory, as a target
    ///  whose BASIC is a program checks, so that the debugger need not find <see cref="Hosting.BasicRom.Gone"/>'s
    ///  statement, or <see cref="Hosting.BasicRom.StatementStart"/>'s when it brings BASIC back to its prompt, through
    ///  the CPU's view of memory, which may have a ROM banked over it, or where no loaded source covers it.
    /// </summary>
    bool BasicRomInMemory => false;

    /// <summary>
    ///  Gets whether BASIC is in direct mode, running no line of the program, as its dialect reads it, or with no BASIC.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A target whose BASIC runs a line that its dialect cannot see in memory alone says so here, as Level I's
    ///   READ, which keeps its line on the stack while it stores a DATA item.
    ///  </para>
    /// </remarks>
    bool BasicInDirectMode => Basic is not { } dialect || dialect.InDirectMode(new TargetBasicMemory(this));

    /// <summary>
    ///  Gets what to do when BASIC is not in direct mode and the debugger cannot bring it there, for a target where
    ///  that can mean more than a program running; null for the session's own message. A target that gives one is
    ///  refused at once while <see cref="BasicPagedIn"/> is false.
    /// </summary>
    string? BasicAwayMessage => null;

    /// <summary>
    ///  Gets the number of the BASIC line running, or last run.
    /// </summary>
    int BasicCurrentLine => Basic is { } dialect
        ? Peek((ushort)dialect.Pointers.CurrentLine) | (Peek((ushort)(dialect.Pointers.CurrentLine + 1)) << 8)
        : 0;

    /// <summary>
    ///  Gets the statement that starts at an instruction: its line's number and the address of its first byte.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Microsoft BASICs start every statement at <see cref="Hosting.BasicRom.Gone"/>. A BASIC that starts them in
    ///   more than one place, or only sometimes at one, says so here, as AppleSoft does under ProDOS's BASIC.SYSTEM,
    ///   which enters each statement past <c>GONE</c>.
    ///  </para>
    /// </remarks>
    /// <param name="pc">The instruction's address.</param>
    /// <returns>The statement, or null when none starts there.</returns>
    (int Line, int Address)? BasicStatementStart(ushort pc) =>
        BasicRom is { } rom && pc == rom.Gone ? (BasicCurrentLine, BasicTextPointer + 1) : null;

    /// <summary>
    ///  Gets the GOSUBs in progress, most recent first: the line each was in and the address before the place it
    ///  returns to; null when they are read from the CPU's stack by their tokens, as the Microsoft BASICs keep them.
    /// </summary>
    IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs => null;

    /// <summary>
    ///  Gets the calls in progress, most recent first, for a BASIC with more kinds than GOSUB, as BBC BASIC's PROCs
    ///  and FNs: the line each was made from, the address before the place it returns to, and its kind; null to take
    ///  <see cref="BasicGosubs"/>, each a GOSUB.
    /// </summary>
    IReadOnlyList<(int Line, int TextPointer, string Kind)>? BasicCalls => null;

    /// <summary>
    ///  Gets the text pointer at the start of a statement, at <see cref="Hosting.BasicRom.Gone"/>: the colon or line
    ///  start before the statement.
    /// </summary>
    int BasicTextPointer => 0;

    /// <summary>
    ///  Gets the address of BASIC's most recent stack entry, a FOR or GOSUB, as saved when the statement began.
    /// </summary>
    int BasicStack => 0;

    /// <summary>
    ///  Gets the address of BASIC's most recent stack entry from the stack pointer, which is right at
    ///  <see cref="Hosting.BasicRom.Gone"/> even where the saved one is stale, as AppleSoft's is after a GOSUB.
    /// </summary>
    int BasicLiveStack => 0;

    /// <summary>
    ///  Gets the size of a FOR entry on BASIC's stack.
    /// </summary>
    int BasicForSize => 0;

    /// <summary>
    ///  Gets the size of a GOSUB entry on BASIC's stack, with anything left under it.
    /// </summary>
    int BasicGosubSize => 5;

    /// <summary>
    ///  Describes the error being reported, at <see cref="Hosting.BasicRom.Error"/>.
    /// </summary>
    /// <returns>The error's code as BASIC gives it, its message, and whether an error handler will take it.</returns>
    (int Code, string Message, bool Handled) BasicError() => (0, "error", false);

    /// <summary>
    ///  Moves BASIC to another statement, at <see cref="Hosting.BasicRom.Gone"/>: sets the current line and the text
    ///  pointer the statement fetch continues from. A statement start past <c>GONE</c> moves back to it.
    /// </summary>
    /// <param name="line">The line number.</param>
    /// <param name="textPointer">The address before the statement's first byte.</param>
    void SetBasicStatement(int line, int textPointer) => throw new NotSupportedException("This machine has no BASIC.");

    /// <summary>
    ///  Tests whether an address is one a BASIC step into machine code steps over now: the machine's ROM, a
    ///  cartridge's included, rather than RAM, and on some targets more, each saying which: the BBC Micro's I/O pages,
    ///  the CoCo 3's copy of its ROM in RAM while its map is in place, or MBASIC and CP/M from the BDOS up on the Kaypro
    ///  while MBASIC runs.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is ROM, or what the target counts with it.</returns>
    bool InRom(uint address) => false;

    /// <summary>
    ///  Puts BASIC at its prompt, as after an error or a typed line: resets its stack and flags, marks direct
    ///  mode, and continues at the command loop. The CPU must be between instructions.
    /// </summary>
    /// <param name="rom">The ROM's addresses.</param>
    void EnterBasicPrompt(BasicRom rom) => throw new NotSupportedException("This machine has no BASIC.");

    /// <summary>
    ///  Gets the address a register's value points at, for the memory view the Variables view opens from it.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="value">Its value.</param>
    /// <returns>The address, or null when the register does not hold one.</returns>
    int? PointsTo(IsaRegister register, long value) => register.Bits >= 16 ? (int)(value & 0xFFFF) : null;

    /// <summary>
    ///  Runs one cycle and tracks the calls it makes and returns from.
    /// </summary>
    /// <returns>Whether the cycle fetched an opcode, which starts an instruction.</returns>
    /// <exception cref="InvalidOperationException">The CPU stopped.</exception>
    bool StepCycle();

    /// <summary>
    ///  Runs cycles with nothing tracked for a debugger, for a host that runs the machine with none attached.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The calls and statements <see cref="StepCycle"/> tracks are not followed, and the call stack is cleared
    ///   after, so a debug session runs this way only before it starts, as a project launch boots the Apple II's
    ///   ROM: it is a third or more faster than stepping, at the cost of what only a debugger shows.
    ///  </para>
    /// </remarks>
    /// <param name="cycles">The cycles to run; some machines can advance more clock cycles than requested.</param>
    /// <exception cref="InvalidOperationException">The CPU stopped.</exception>
    void RunCycles(int cycles)
    {
        for (int count = 0; count < cycles; count++) { StepCycle(); }
    }

    /// <summary>
    ///  Gets the call an instruction makes, for call cycle counts and contract checks.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The routine it calls and the instruction's length, or null when it is not a call.</returns>
    (uint Target, int Length)? CallAt(uint address);

    /// <summary>
    ///  Describes the trap an instruction would take, such as the 6502's BRK, for the BRK filter to stop at.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The stop's description, or null when it does not trap.</returns>
    string? Trap(uint address);

    /// <summary>
    ///  Names the operating system call an instruction makes, such as an Apple III program's BRK into SOS.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The call's name and number, or null when it makes none.</returns>
    (string Name, byte Number)? SystemCall(uint address) => null;

    /// <summary>
    ///  Describes the operating system call an instruction makes with its main parameters, for a log message's
    ///  <c>{sos}</c>.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The description, or null when it makes none.</returns>
    string? DescribeSystemCall(uint address) => null;

    /// <summary>
    ///  Gets whether the machine has a video beam that scanline breakpoints can stop on.
    /// </summary>
    bool HasBeam => false;

    /// <summary>
    ///  Sets the beam positions scanline breakpoints stop at, replacing any before.
    /// </summary>
    /// <param name="positions">Each a cycle within the video frame: the scanline times 65, plus the column.</param>
    void SetBeamBreaks(IReadOnlyCollection<int> positions)
    {
    }

    /// <summary>
    ///  Gets the beam position a scanline breakpoint stops at before the next cycle.
    /// </summary>
    /// <returns>The position, as a cycle within the video frame, or null.</returns>
    int? CycleBreak() => null;

    /// <summary>
    ///  Writes memory for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    void Poke(uint address, byte value);

    /// <summary>
    ///  Gets whether <see cref="Poke"/> can write an address now: whether it reads RAM rather than ROM, I/O or
    ///  nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether a write would succeed.</returns>
    bool CanPoke(uint address);

    /// <summary>
    ///  Gets the characters the machine's text screen shows for its bytes, for memory views; null when the
    ///  debugger cannot draw them.
    /// </summary>
    ICharacterSet? CharacterSet => null;

    /// <summary>
    ///  Reads memory through an Apple III extended address, as an indirect access through zero page with that X-byte
    ///  would; a machine without extended addressing reads the address as mapped now.
    /// </summary>
    /// <param name="xByte">The X-byte; without bit 7, the address as mapped now.</param>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    byte PeekFar(byte xByte, uint address) => Peek(address);

    /// <summary>
    ///  Writes memory through an Apple III extended address.
    /// </summary>
    /// <param name="xByte">The X-byte; without bit 7, the address as mapped now.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    void PokeFar(byte xByte, uint address, byte value) => Poke(address, value);

    /// <summary>
    ///  Copies a program into RAM.
    /// </summary>
    /// <param name="address">The load address.</param>
    /// <param name="bytes">The program.</param>
    /// <exception cref="ArgumentException">The program does not fit in RAM.</exception>
    void Load(int address, ReadOnlySpan<byte> bytes);

    /// <summary>
    ///  Adds the modules for the SDK's sources of the machine's ROMs.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="directory">The SDK ROM source directory, or null for the copy beside the host.</param>
    void AddSdkModules(DebugInfo debug, string? directory);

    /// <summary>
    ///  Adds modules for code the machine has loaded since the last call, such as the drivers an operating system
    ///  relocates as it boots. The session calls it while running and at each stop, so it must be cheap when
    ///  nothing has changed.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <returns>Whether it added any, so that source breakpoints bind again.</returns>
    bool AddLoadedModules(DebugInfo debug) => false;

    /// <summary>
    ///  Gets Apple Pascal's p-machine on a machine that can run it, or null.
    /// </summary>
    PascalRuntime? Pascal => null;

    /// <summary>
    ///  Gets whether a launched source's single-statement macros debug as their call line.
    /// </summary>
    /// <param name="dialect">The source's dialect.</param>
    /// <returns>Whether to collapse them.</returns>
    bool CollapsesMacros(AssemblyDialect? dialect) => dialect == AssemblyDialect.Macro10;

    /// <summary>
    ///  Gets the machine's installed hardware, in the order the Retro Devices view lists it: built-in parts, then
    ///  each slot or option, empty ones included, with the devices on each.
    /// </summary>
    /// <returns>The rows.</returns>
    IReadOnlyList<HardwareRow> Hardware();

    /// <summary>
    ///  Gets the display frame the panel draws, without the video's pixels: text rows, the video's size and the
    ///  machine's status. Its <c>video</c> object takes the pixels from <see cref="RenderVideo"/>.
    /// </summary>
    /// <param name="running">Whether the machine is running.</param>
    /// <returns>The frame's state.</returns>
    JsonObject DisplayState(bool running);

    /// <summary>
    ///  Reads a named text surface without making a frame.
    /// </summary>
    /// <param name="surface">The requested text surface.</param>
    /// <returns>Its state, or null if the target does not expose it.</returns>
    DebugTextSurface? ReadTextSurface(string surface) => null;

    /// <summary>
    ///  Gets the standalone video metadata without rendering its pixels.
    /// </summary>
    /// <returns>The owned video object, or null if no pixel display is available.</returns>
    JsonObject? VideoState() => DisplayState(running: false).Object("video")?.DeepClone().AsObject();

    /// <summary>
    ///  Gets the monitors the video can be shown on, from <see cref="DebugScreens"/>, the default first.
    /// </summary>
    IReadOnlyList<string> Screens { get; }

    /// <summary>
    ///  Gets or sets the monitor the video is shown on, one of <see cref="Screens"/>.
    /// </summary>
    /// <exception cref="ArgumentException">The machine has no such monitor.</exception>
    string Screen { get; set; }

    /// <summary>
    ///  Renders the video as the beam drew it, into a buffer the target keeps.
    /// </summary>
    /// <returns>The RGBA pixels, valid until the next call.</returns>
    ReadOnlySpan<byte> RenderVideo();

    /// <summary>
    ///  Gets the size of the frame <see cref="RenderVideo"/> renders, which <see cref="DisplayState"/>'s
    ///  <c>video</c> object gives as its <c>width</c> and <c>height</c>.
    /// </summary>
    (int Width, int Height) VideoSize { get; }

    /// <summary>
    ///  Gets the whole display frame, its pixels included as base64, for a request.
    /// </summary>
    /// <param name="running">Whether the machine is running.</param>
    /// <returns>The frame.</returns>
    JsonObject DisplayFrame(bool running)
    {
        JsonObject frame = DisplayState(running);
        if (frame["video"] is JsonObject video) { video["pixels"] = Convert.ToBase64String(RenderVideo()); }
        return frame;
    }

    /// <summary>
    ///  Takes the audio the machine made since the last call, for the panel to play while running.
    /// </summary>
    /// <returns>
    ///  The <c>rate</c>, <c>channels</c> and base64 16-bit PCM <c>samples</c>, or null when sound is off or nothing
    ///  has collected.
    /// </returns>
    JsonObject? TakeAudio() => TakeAudio(out PcmBlock block) ? block.ToJson() : null;

    /// <summary>
    ///  Takes the audio the machine made since the last call as 16-bit PCM, for a player in the same process.
    /// </summary>
    /// <param name="block">The samples, valid until the machine makes or takes more sound.</param>
    /// <returns>Whether sound is on and any samples had collected.</returns>
    bool TakeAudio(out PcmBlock block)
    {
        block = default;
        return false;
    }

    /// <summary>
    ///  Types a key.
    /// </summary>
    /// <param name="code">
    ///  The ASCII code, 0-127, or above it a machine's own code for a key that types no character, as the BBC Micro's
    ///  cursor, COPY and function keys, or the Atari's console keys.
    /// </param>
    /// <returns>Whether the keyboard has a key for it; a character it has none for is left out.</returns>
    bool Key(int code);

    /// <summary>
    ///  Gets whether this target has a guest-demand profile, independent of the currently executing code.
    /// </summary>
    bool SupportsGuestInput => false;

    /// <summary>
    ///  Gets the verified, currently blocking keyboard operation, or null when it is unknown. The caller must
    ///  already be at a boundary of the machine CPU.
    /// </summary>
    /// <returns>The current input path, if verified.</returns>
    GuestInputPath? WaitingForInput() => null;

    /// <summary>
    ///  Gets the count of queued or latched physical keys, when the device can report it.
    /// </summary>
    int? PendingKeys => null;

    /// <summary>
    ///  Observes bytes accepted by the named native console sink.
    /// </summary>
    /// <param name="name">The sink to observe.</param>
    /// <param name="sink">Receives bytes, or null to stop observing.</param>
    /// <returns>Whether the named sink is available.</returns>
    bool SetConsoleSink(string name, Action<byte>? sink) => false;

    /// <summary>
    ///  Enables accelerated, non-human-paced text I/O when this target supports it.
    /// </summary>
    /// <param name="enabled">Whether to use fast I/O.</param>
    /// <returns>Whether the requested mode is supported.</returns>
    bool SetFastIo(bool enabled) => !enabled;

    /// <summary>
    ///  Gets how far apart pasted keys go, in cycles at ClockHertz: between keys, and after a RETURN; hosts convert
    ///  them to machine ticks. Null queues them all at once, as the keyboard holds them until a program takes each.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A program that keeps its own type-ahead, as Apple Pascal's Editor does, can lose keys that come faster than
    ///   it empties it, such as while it scrolls after a line.
    ///  </para>
    /// </remarks>
    (ulong Key, ulong Line)? TypingPace => null;

    /// <summary>
    ///  Presses the machine's reset: CONTROL-RESET on the IIe, the reset button on the Model I.
    /// </summary>
    void Reset();

    /// <summary>
    ///  Gets whether a reset pressed since has just reached its handler's first instruction, once: the IIe's reset
    ///  vector, or the Model I's non-maskable interrupt at <c>$0066</c>.
    /// </summary>
    /// <returns>True once, at that instruction.</returns>
    bool TakeResetStop() => false;

    /// <summary>
    ///  Gets the machine's own requests, by DAP command.
    /// </summary>
    IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <summary>
    ///  Gets the machine's own events, sent on each stop and with each running frame.
    /// </summary>
    /// <returns>Each event's name and body.</returns>
    IEnumerable<(string Event, JsonObject Body)> StatusEvents();

    /// <summary>
    ///  Gets the machine's installed devices, such as its floppy and tape drives.
    /// </summary>
    IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Carries out a <c>retro/device</c> action on one of <see cref="Devices"/>.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <param name="action"><c>insert</c>, <c>eject</c>, <c>record</c>, <c>writeProtect</c> or <c>save</c>.</param>
    /// <param name="args">
    ///  The request: <c>path</c> for insert and record, and for save when not the media's own image;
    ///  <c>writeProtected</c> for writeProtect.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  The device does not support the action, or an argument is missing.
    /// </exception>
    void DeviceAction(IDevice device, string action, JsonObject args);

    /// <summary>
    ///  Changes a row of the installed hardware, such as putting a card in a free slot or taking one out.
    /// </summary>
    /// <param name="id">The row, such as <c>slot5</c>.</param>
    /// <param name="action">What to do: an action the row lists.</param>
    /// <param name="args">The request's arguments, such as the card to add.</param>
    /// <exception cref="ArgumentException">The row does not take the action, or an argument is wrong.</exception>
    void HardwareAction(string id, string action, JsonObject args) =>
        throw new ArgumentException($"The {id} hardware cannot be changed while the machine runs.");

    /// <summary>
    ///  Gets the cards in the machine's slots, for a later launch to restore, such as <c>{ "4": "mockingboard" }</c>.
    /// </summary>
    /// <returns>Each slot's card, <c>empty</c> for none, or null for a machine without slots.</returns>
    JsonObject? Cards() => null;

    /// <summary>
    ///  Puts the cards a saved <see cref="Cards"/> lists into their slots, replacing what the launch put there.
    /// </summary>
    /// <param name="cards">The saved cards.</param>
    /// <returns>What could not be restored, one message each.</returns>
    IEnumerable<string> RestoreCards(JsonObject cards) => [];
}
