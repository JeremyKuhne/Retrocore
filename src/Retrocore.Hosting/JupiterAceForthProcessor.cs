// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Hosting;

/// <summary>
///  The Jupiter Ace's FORTH as a processor of its own beside the Z80: it runs the lists of words that <c>:</c> makes,
///  in RAM and in the ROM, where much of FORTH is such lists.
/// </summary>
/// <remarks>
///  <para>
///   The ROM's <c>Next</c> reads each word of a list, and this view follows it from there. Between two of them the Z80
///   runs the word's machine code. So the program counter is the place in the list of the word that runs or is about to
///   be read, and it can be set only as one is read.
///  </para>
///  <para>
///   Its memory is the Z80's, by the name <c>forth</c>, so that a breakpoint there is one on a word of a list and the
///   disassembly there has the words' names.
///  </para>
/// </remarks>
internal sealed class JupiterAceForthProcessor : DebugProcessorBase, IBesideProcessor, IDebugDisassembly
{
    // A frame's registers, in the order of ForthIsa's.
    private const int DataStackIndex = 1;
    private const int ReturnStackIndex = 2;
    private const int DepthIndex = 3;
    private const int TopIndex = 4;
    private const int ShownNumbers = 4;

    private static readonly DebugRegisters s_registers = new(ForthIsa.Description);

    private readonly JupiterAceDebugTarget _host;
    private readonly JupiterAceMachine _machine;
    private readonly JupiterAceDictionary _dictionary;
    private readonly JupiterAceForthCallStack _calls;
    private readonly InterruptedBoundaries _interrupted = new();

    // Where the ROM reads a list's next word, whose place HL has; the machine code that ends a list; and the first cell
    // of the list that takes the typed lines, from which FORTH starts again after an error.
    private readonly ushort _fetch;
    private readonly ushort _exit;
    private readonly ushort _lines;

    // The variables with the ends of the data stack and the dictionary, and the bytes between that and an empty stack.
    private readonly ushort _stackEnd;
    private readonly ushort _dictionaryEnd;
    private readonly int _gap;

    private DebugFrame _fetched;
    private int _size;
    private bool _exits;
    private bool _following;
    private bool _atFetch;

    /// <summary>
    ///  Creates the view.
    /// </summary>
    /// <param name="host">The machine, whose ROM is the one that the source assembles to.</param>
    /// <param name="symbols">The symbols of the ROM's source.</param>
    /// <param name="dictionary">The dictionary.</param>
    internal JupiterAceForthProcessor(
        JupiterAceDebugTarget host,
        IReadOnlyDictionary<string, long> symbols,
        JupiterAceDictionary dictionary)
    {
        _host = host;
        _machine = host.Machine;
        _dictionary = dictionary;
        _calls = new(host.Peek);
        _fetch = (ushort)symbols["Next::AtAddress"];
        _exit = (ushort)symbols["Exit::Code"];
        _lines = (ushort)symbols["MainLoop::NextLine"];
        _stackEnd = (ushort)symbols["StackEnd"];
        _dictionaryEnd = (ushort)symbols["DictionaryEnd"];
        _gap = (int)symbols["STACK_GAP"];
        Bank = new(
            "forth",
            "FORTH's words",
            [.. Enum.GetValues<JupiterAceMemoryArea>().Where(area => area != JupiterAceMemoryArea.Empty).Cast<Enum>()],
            [(0x0000, 0x10000)],
            address => host.KindAt(address) == "none" ? null : host.Peek(address),
            (address, value) => TryPoke(address, value),
            ForthIsa.InstructionSet,
            address => host.CanPoke(address),
            AreaAt: address => host.ReadArea(address))
        {
            Disassembly = this
        };
    }

    /// <summary>
    ///  Gets the memory as a bank, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <summary>
    ///  Follows FORTH after a T-state.
    /// </summary>
    internal void Follow()
    {
        Z80Processor<JupiterAceBus> processor = _machine.Processor;
        if (!processor.IsInstructionBoundary)
        {
            if (_atFetch)
            {
                _atFetch = false;
                if (processor.IsTakingInterrupt) { _interrupted.Took(_fetch, (ushort)_fetched.StackPointer); }
            }

            return;
        }

        if (processor.Registers.PC != _fetch || _atFetch) { return; }
        _atFetch = true;
        if (_interrupted.Returned(_fetch, processor.Registers.SP)) { return; }

        DebugFrame frame = ReadFrame(processor.Registers);
        if (_following)
        {
            _calls.Complete(_fetched, frame, _size, _exits);
            if (frame.ProgramCounter == _lines) { _calls.Reset(); }
        }

        Start(frame);
        _following = true;
        Boundaries++;
    }

    /// <summary>
    ///  Forgets the calls, as the machine starts again or goes on from a snapshot.
    /// </summary>
    internal void Forget()
    {
        _calls.Reset();
        _interrupted.Clear();
        _following = false;
        _atFetch = false;
    }

    /// <inheritdoc/>
    public override string ThreadName => "FORTH";

    /// <inheritdoc/>
    public override string Cpu => ForthIsa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => ForthIsa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None: what a word reads and writes are the Z80's cycles.
    ///  </para>
    /// </remarks>
    public override ProcessorCycle LastCycle => default;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The registers as the current word started.
    ///  </para>
    /// </remarks>
    public override DebugFrame Frame => _fetched;

    /// <inheritdoc/>
    /// <exception cref="InvalidOperationException">A word is running.</exception>
    public override uint ProgramCounter
    {
        get => _fetched.ProgramCounter;
        set
        {
            if (!_atFetch)
            {
                throw new InvalidOperationException(
                    "FORTH's PC can be set only between two words: step the FORTH thread first.");
            }

            _machine.Processor.Registers = _machine.Processor.Registers with { HL = (ushort)value };
            Start(ReadFrame(_machine.Processor.Registers));
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _atFetch;

    /// <inheritdoc/>
    public override bool IsWaiting => !_following;

    /// <inheritdoc/>
    public override bool InInstruction => _following && !_atFetch;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The data stack, whose last number is <c>TOP</c>.
    ///  </para>
    /// </remarks>
    public override (string Name, ushort Start, int Length) MemoryScope =>
        ("Data stack", StackStart, Math.Max(2, Word(_stackEnd) - StackStart));

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One of the Z80's T-states.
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
    ///   None: whether a word is a call shows only as it runs.
    ///  </para>
    /// </remarks>
    public override (uint Target, int Length)? CallAt(uint address) => null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name != "DEPTH" ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => _host.ReadArea(address);

    /// <inheritdoc/>
    public override string KindAt(uint address) => _host.KindAt(address);

    /// <inheritdoc/>
    public override byte Peek(uint address) => _host.Peek(address);

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => _host.CanPoke(address);

    /// <inheritdoc/>
    public override void Poke(uint address, byte value) => _host.Poke(address, value);

    /// <inheritdoc/>
    int IDebugDisassembly.InstructionAlignment => 1;

    /// <inheritdoc/>
    (int Size, string Text) IDebugDisassembly.Disassemble(uint address, int available) =>
        _dictionary.Disassemble(address, available);

    private ushort StackStart => (ushort)(Word(_dictionaryEnd) + _gap);

    private void Start(in DebugFrame frame)
    {
        _fetched = frame;
        _size = _dictionary.CellSize(frame.ProgramCounter);
        _exits = Word(Word(frame.ProgramCounter)) == _exit;
    }

    private DebugFrame ReadFrame(in Z80Registers registers)
    {
        ushort end = Word(_stackEnd);
        int depth = Math.Max(0, (end - StackStart) / 2);

        // With RAM up to the last address the stack starts at 0, which is above all of it.
        int stackPointer = registers.SP == 0 ? 0x10000 : registers.SP;
        DebugFrame frame = new() { ProgramCounter = registers.HL, StackPointer = stackPointer };
        frame[0] = registers.HL;
        frame[DataStackIndex] = end;
        frame[ReturnStackIndex] = registers.SP;
        frame[DepthIndex] = (uint)depth;
        for (int number = 0; number < Math.Min(depth, ShownNumbers); number++)
        {
            frame[TopIndex + number] = Word((uint)(end - (2 * (number + 1))));
        }

        return frame;
    }

    private bool TryPoke(ushort address, byte value)
    {
        if (!_host.CanPoke(address)) { return false; }
        _host.Poke(address, value);
        return true;
    }

    private ushort Word(uint address) =>
        (ushort)(_host.Peek(address & 0xFFFF) | (_host.Peek((address + 1) & 0xFFFF) << 8));
}
