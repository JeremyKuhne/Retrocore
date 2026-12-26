// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Isa;
using Retrocore.Machines.Alto;

namespace Retrocore.Hosting;

/// <summary>
///  Mesa as a processor of its own beside the Alto's emulated instruction set: the byte codes that its microcode
///  runs, in ROM1 or the control RAM, which Xerox's later programs, such as Laurel, are compiled to.
/// </summary>
/// <remarks>
///  <para>
///   The microcode starts every byte code at one of a few microinstructions (<see cref="AltoMesaStarts"/>), so this
///   view follows Mesa from there. Between two of them the emulator task runs the code, with the other tasks'
///   microinstructions within it. The program counter is the code it runs or is about to run.
///  </para>
///  <para>
///   Its memory, <c>mesa</c>, is the Alto's in the order the byte codes run: byte 2N is the right half of word N and
///   2N+1 its left half, the other way around from the machine's own bytes. The four banks of an extended Alto follow
///   one another, as code segments may be in any.
///  </para>
/// </remarks>
internal sealed class MesaDebugProcessor : DebugProcessorBase, IAreaScopedMemory, IBesideProcessor, IDebugDisassembly
{
    // S registers, from R40B on: LP is the local frame's address plus 6, GP the global frame's plus 4, CP the code
    // segment's address, STK0-STK7 the evaluation stack and WDC the wakeup disable counter.
    private const int LocalFrameRegister = 0x2A;
    private const int LocalFrameOffset = 6;
    private const int GlobalFrameRegister = 0x2B;
    private const int GlobalFrameOffset = 4;
    private const int CodeSegmentRegister = 0x2C;
    private const int StackRegister = 0x30;
    private const int StackWords = 8;
    private const int WakeupDisableRegister = 0x38;
    private const int FirstSRegister = 0x20;

    // R registers: BRKBYTE is the code a breakpoint took the place of, IB the odd byte still to run, MPC the word last
    // read and STKP the words on the stack.
    private const int BreakByteRegister = 0x0;
    private const int OddByteRegister = 0x8;
    private const int CodeWordRegister = 0xD;
    private const int StackPointerRegister = 0xE;

    // A frame's registers, in the order of MesaIsa's.
    private const int LocalFrameIndex = 1;
    private const int GlobalFrameIndex = 2;
    private const int CodeSegmentIndex = 3;
    private const int PrimaryBankIndex = 4;
    private const int StackPointerIndex = 5;
    private const int StackIndex = 6;
    private const int WakeupDisableIndex = StackIndex + StackWords;

    // A bank's bytes, as a shift.
    private const int BankShift = 17;

    // A local frame's words: its global frame, its program counter and the link to go back to.
    private const int SavedCounterWord = 1;
    private const int ReturnLinkWord = 2;

    // A global frame's words that have the code segment's address: the low one, odd while the segment is swapped out,
    // and the high one, whose high byte is 0 in a long address, else the segment is in the primary bank.
    private const int CodeLowWord = 1;
    private const int CodeHighWord = 2;

    private static readonly DebugRegisters s_registers = new(MesaIsa.Description);

    private readonly AltoDebugTarget _host;
    private readonly AltoMachine _machine;
    private readonly AltoMesaStarts _starts;
    private readonly MesaCallStack _calls;
    private DebugFrame _started;
    private byte _code;

    // Whether the microcode is the one for the 1K RAM, which has no XMAR_ and so reads the code from the primary bank,
    // whatever the alternate bank is.
    private bool _isShort;
    private bool _following;
    private bool _atStart;
    private int _boots;

    /// <summary>
    ///  Creates the view.
    /// </summary>
    /// <param name="host">The Alto.</param>
    /// <param name="starts">The microinstructions that start the byte codes.</param>
    internal MesaDebugProcessor(AltoDebugTarget host, AltoMesaStarts starts)
    {
        _host = host;
        _machine = host.Machine;
        _starts = starts;
        _calls = new(this);
        int banks = _machine.Memory.BankCount;
        Bank = new(
            "mesa",
            "Memory in Mesa's byte order",
            [MesaMemoryArea.Mesa],
            [(0x0000, banks << BankShift)],
            address => Peek(address),
            (address, value) => TryPoke(address, value),
            MesaIsa.InstructionSet,
            ScopesAreas: true)
        {
            Wide = new(banks == 1 ? BankShift : BankShift + 2, Peek, TryPoke, CanPoke),
            Disassembly = this
        };
    }

    /// <inheritdoc/>
    public bool ScopesAreas => true;

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   True within every emulated instruction once Mesa has started, as the microcode doesn't tell when a program is
    ///   done.
    ///  </para>
    /// </remarks>
    public bool RunsWithinInstruction => _following && !_host.IsInstructionBoundary;

    /// <summary>
    ///  Gets the memory as a bank, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    /// <summary>
    ///  Notes a byte code that the emulator task is about to start, after a cycle.
    /// </summary>
    /// <param name="trackCalls">Whether to follow calls in addition to keeping the current byte code.</param>
    internal void Follow(bool trackCalls = true)
    {
        // A program can boot the Alto too.
        if (_machine.Boots != _boots) { Forget(); }
        AltoEngine<AltoMachine> engine = _machine.Engine;
        if (engine.InstructionTask != AltoTasks.Emulator) { return; }
        AltoMicroinstruction start = engine.InstructionBank == AltoMicrocodeBank.Rom0 ? default : engine.Instruction;
        bool even = start == _starts.Even || start == _starts.BreakEven;

        // Mesa also runs IB when it is 0, with the odd byte done, as that goes on to the next word. No code starts
        // there: the microcode passes a NOOP at an odd byte without starting it.
        bool atStart = even
            || (start == _starts.Odd && engine.R[OddByteRegister] != 0)
            || start == _starts.BreakOdd;

        bool started = atStart && !_atStart;
        _atStart = atStart;

        // A cycle that waits on the memory leaves it at the same start.
        if (!started) { return; }

        int bankRegister = _machine.Memory.GetBankRegister(AltoTasks.Emulator);
        _isShort = engine.InstructionBank == AltoMicrocodeBank.Ram0;
        int codeBank = _isShort ? bankRegister >> 2 : bankRegister & 3;
        uint place = ((uint)codeBank << BankShift) | ((uint)engine.R[CodeWordRegister] << 1);
        DebugFrame frame = ReadFrame(even ? place : place + 1, codeBank);

        // A block transfer stops for an interrupt and then starts again where it was, which is within the one code.
        // After another process's codes it counts as started again.
        if (_following
            && frame.ProgramCounter == _started.ProgramCounter
            && LocalFrame(frame) == LocalFrame(_started)
            && MesaByteCodes.Name(_code) is "BLT" or "BLTC" or "BLTL" or "BITBLT")
        {
            _atStart = false;
            return;
        }

        if (trackCalls && _following) { _calls.Complete(_started, frame, _code); }
        _started = frame;
        _code = start == _starts.Odd
            ? (byte)engine.R[OddByteRegister]
            : start == _starts.Even ? Peek(place) : (byte)engine.R[BreakByteRegister];

        _following = true;
        Boundaries++;
    }

    /// <summary>
    ///  Leaves the current code's start when the emulator runs in ROM0.
    /// </summary>
    internal void LeaveBoundary() => _atStart = false;

    /// <summary>
    ///  Discards untracked call history, retaining the frame for a pause unless the Alto booted.
    /// </summary>
    internal void EndUntrackedRun()
    {
        if (_machine.Boots != _boots) { Forget(); }
        else { _calls.Reset(); }
    }

    /// <summary>
    ///  Forgets the calls and the code last started, as the Alto starts again.
    /// </summary>
    internal void Forget()
    {
        _boots = _machine.Boots;
        _calls.Reset();
        _started = default;
        _following = false;
        _atStart = false;
    }

    /// <summary>
    ///  Gets a register frame's local frame.
    /// </summary>
    /// <param name="frame">The registers.</param>
    /// <returns>The address of the local frame, in the primary bank.</returns>
    internal static ushort LocalFrame(in DebugFrame frame) => (ushort)frame[LocalFrameIndex];

    /// <summary>
    ///  Gets the local frame that another returns to, by its return link.
    /// </summary>
    /// <param name="localFrame">The local frame.</param>
    /// <returns>
    ///  The caller's, or null when the link is no local frame's, such as an outermost procedure's or a port's.
    /// </returns>
    internal ushort? CallerOf(ushort localFrame)
    {
        ushort link = Word(PrimaryBank, localFrame + ReturnLinkWord);
        return link == 0 || (link & 3) != 0 ? null : link;
    }

    /// <summary>
    ///  Gets the registers that a local frame goes on with, which is all that memory keeps of them.
    /// </summary>
    /// <param name="localFrame">The local frame.</param>
    /// <returns>The registers, with the program counter at the code after the call, and an empty stack.</returns>
    internal DebugFrame ResumeFrame(ushort localFrame)
    {
        int primary = PrimaryBank;
        ushort globalFrame = Word(primary, localFrame);
        ushort high = Word(primary, globalFrame + CodeHighWord);
        int bank = !_isShort && (high & 0xFF00) == 0 ? high & 3 : primary;
        int code = Word(primary, globalFrame + CodeLowWord) & ~1;

        // Counted in words from the code segment: positive for the even byte, negative for the odd one.
        short counter = (short)Word(primary, localFrame + SavedCounterWord);
        ushort word = (ushort)(code + Math.Abs((int)counter));
        uint place = ((uint)bank << BankShift) | ((uint)word << 1) | (counter < 0 ? 1u : 0u);
        DebugFrame frame = new() { ProgramCounter = place };
        frame[0] = place;
        frame[LocalFrameIndex] = localFrame;
        frame[GlobalFrameIndex] = globalFrame;
        frame[CodeSegmentIndex] = ((uint)bank << 16) | (uint)code;
        frame[PrimaryBankIndex] = (uint)primary;
        return frame;
    }

    /// <inheritdoc/>
    public override string ThreadName => "Mesa";

    /// <inheritdoc/>
    public override string Cpu => MesaIsa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => MesaIsa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None: what a byte code reads and writes are the microcode's references.
    ///  </para>
    /// </remarks>
    public override ProcessorCycle LastCycle => default;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The registers as the current code started, as within it the microcode keeps parts of them elsewhere.
    ///  </para>
    /// </remarks>
    public override DebugFrame Frame => _started;

    /// <inheritdoc/>
    /// <exception cref="InvalidOperationException">
    ///  Always when set, as the microcode has fetched the code by then.
    /// </exception>
    public override uint ProgramCounter
    {
        get => _started.ProgramCounter;
        set => throw new InvalidOperationException(
            "Mesa's PC can't be set: the microcode has already fetched the byte code there.");
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _atStart;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Until a program starts Mesa, there is no code at its program counter to run. Once one has, Mesa is within its
    ///   last code while the emulated instructions run, as the microcode doesn't tell whether they come back to it.
    ///  </para>
    /// </remarks>
    public override bool IsWaiting => !_following;

    /// <inheritdoc/>
    public override bool InInstruction => _following && !_atStart;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The allocation vector, from word 1000B, and the system dispatch vector, from 1100B, in the first memory bank,
    ///   where Mesa keeps its frames unless its loader picked another primary bank.
    ///  </para>
    /// </remarks>
    public override (string Name, ushort Start, int Length) MemoryScope => ("AV and SD", 0x400, 0x100);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One of the Alto's cycles.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        ulong before = Boundaries;
        _host.StepCycle();
        return Boundaries != before;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None: a call's procedure is found through a link, not in the code.
    ///  </para>
    /// </remarks>
    public override (uint Target, int Length)? CallAt(uint address) => null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The frames are addressed by word in the primary bank, and the code segment by word in all four.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name switch
    {
        "PC" => (int)value,
        "L" or "G" => (PrimaryBank << BankShift) | ((int)value << 1),
        "C" => (int)value << 1,
        _ => null
    };

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => MesaMemoryArea.Mesa;

    /// <inheritdoc/>
    public override string KindAt(uint address) => IsBankZero(address) ? _host.KindAt(address ^ 1) : "ram";

    /// <inheritdoc/>
    public override byte Peek(uint address)
    {
        if (IsBankZero(address)) { return _host.Peek(address ^ 1); }
        ushort word = _machine.Memory.Bank(BankOf(address))[(int)(address >> 1) & 0xFFFF];
        return (byte)((address & 1) == 0 ? word : word >> 8);
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => !IsBankZero(address) || _host.CanPoke(address ^ 1);

    /// <inheritdoc/>
    public override void Poke(uint address, byte value)
    {
        if (IsBankZero(address))
        {
            _host.Poke(address ^ 1, value);
            return;
        }

        ref ushort word = ref _machine.Memory.Bank(BankOf(address))[(int)(address >> 1) & 0xFFFF];
        word = (ushort)((address & 1) == 0 ? (word & 0xFF00) | value : (word & 0xFF) | (value << 8));
    }

    /// <inheritdoc/>
    int IDebugDisassembly.InstructionAlignment => 1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Operands are in octal, as Xerox's documents write them, but a jump's target is an address in this memory, in
    ///   hexadecimal as the view's addresses are.
    ///  </para>
    /// </remarks>
    (int Size, string Text) IDebugDisassembly.Disassemble(uint address, int available)
    {
        // A code near the end of memory may have its operands past it. A word's right half, its even byte, is first.
        uint last = address + (uint)available - 1;
        MesaInstruction code = MesaByteCodes.Decode(
            word => (uint)word << 1 <= last ? WordAt((uint)word << 1) : (ushort)0,
            (int)address);

        string text = code.Target is { } target ? $"{MesaByteCodes.Name(Peek(address))} ${(uint)target & Bank.AddressMask:X5}" : code.Text;
        return (Math.Min(code.Next - code.Start, available), text);
    }

    // Writes a byte, or returns false where a write changes none.
    private bool TryPoke(uint address, byte value)
    {
        if (!CanPoke(address)) { return false; }
        Poke(address, value);
        return true;
    }

    private int PrimaryBank => _machine.Memory.GetBankRegister(AltoTasks.Emulator) >> 2;

    private static bool IsBankZero(uint address) => address >> BankShift == 0;

    // An Alto without the extended memory has the one bank.
    private int BankOf(uint address) => (int)(address >> BankShift) % _machine.Memory.BankCount;

    private ushort Word(int bank, int address) => WordAt(((uint)bank << BankShift) | ((uint)(ushort)address << 1));

    private ushort WordAt(uint address) => (ushort)(Peek(address) | (Peek(address + 1) << 8));

    private DebugFrame ReadFrame(uint place, int codeBank)
    {
        AltoEngine<AltoMachine> engine = _machine.Engine;
        int depth = engine.R[StackPointerRegister];
        int bank = engine.GetSRegisterBank(AltoTasks.Emulator);
        DebugFrame frame = new() { ProgramCounter = place, StackPointer = depth };
        frame[0] = place;
        frame[LocalFrameIndex] = (ushort)(S(LocalFrameRegister) - LocalFrameOffset);
        frame[GlobalFrameIndex] = (ushort)(S(GlobalFrameRegister) - GlobalFrameOffset);
        frame[CodeSegmentIndex] = ((uint)codeBank << 16) | S(CodeSegmentRegister);
        frame[PrimaryBankIndex] = (uint)PrimaryBank;
        frame[StackPointerIndex] = (uint)depth;
        for (int word = 0; word < StackWords; word++) { frame[StackIndex + word] = S(StackRegister + word); }
        frame[WakeupDisableIndex] = S(WakeupDisableRegister);
        return frame;

        ushort S(int register) => engine.GetS(bank, register - FirstSRegister);
    }
}
