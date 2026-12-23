// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using Retrocore.Isa;
using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

/// <summary>
///  GPL, the byte code the TI-99/4A's console ROM interprets from the GROMs, as a processor of its own beside the
///  TMS 9900: TI BASIC, the title screen and many cartridges are written in it.
/// </summary>
/// <remarks>
///  <para>
///   The console ROM's interpreter runs GPL, and this view follows it from where it fetches each instruction. Between
///   two fetches the TMS 9900 runs the instruction, for as long as that takes: <c>EXEC</c> runs a TI BASIC program's
///   statements up to one that is GPL's, such as <c>PRINT</c>. So the program counter is the instruction it runs or
///   is about to fetch, and it can be set only at a fetch.
///  </para>
///  <para>
///   Its memory is the GROMs' own address space, read without moving their address counters. GPL's variables are in the
///   processor's memory, from <c>&gt;8300</c>, and in the VDP's.
///  </para>
/// </remarks>
internal sealed class GplDebugProcessor : DebugProcessorBase, IAreaScopedMemory, IBesideProcessor
{
    private const ushort ScratchpadStart = 0x8300;
    private const ushort SubroutineStackPointer = 0x8373;
    private const ushort StatusByte = 0x837C;
    private const byte CallOpcode = 0x06;

    private static readonly DebugRegisters s_registers = new(GplIsa.Description);

    private readonly Ti99DebugTarget _host;
    private readonly GplCallStack _calls;
    private DebugFrame _fetched;
    private byte _opcode;
    private bool _following;

    /// <summary>
    ///  Creates the view.
    /// </summary>
    /// <param name="host">The console.</param>
    internal GplDebugProcessor(Ti99DebugTarget host)
    {
        _host = host;
        _calls = new(address => host.Peek(address));
        Bank = new(
            "grom",
            "GROM",
            [Ti99GromArea.Grom],
            [(0x0000, 0x10000)],
            PeekByte,
            Poke: null,
            GplIsa.InstructionSet,
            ScopesAreas: true)
        {
            Regions =
            [
                .. host.Machine.Console.Bus.Groms.Select(grom => new DebugRegion(
                    $"GROM {grom.Number}",
                    (ushort)(grom.Number * Tmc0430.Space),
                    grom.Contents.Length,
                    "rom"))
            ]
        };
    }

    /// <inheritdoc/>
    public bool ScopesAreas => true;

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <summary>
    ///  Gets the GROMs as a bank of the machine's memory, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    /// <summary>
    ///  Notes the instruction the interpreter is about to fetch, and what the one before it did to the calls.
    /// </summary>
    /// <param name="address">Its address in GROM.</param>
    internal void Fetches(ushort address)
    {
        DebugFrame frame = FrameAt(address);
        if (_following) { _calls.Complete(_fetched, frame, _opcode); }
        _fetched = frame;
        _opcode = Peek(address);
        _following = true;
        Boundaries++;
    }

    /// <summary>
    ///  Forgets the calls, as the console starts again or the debugger puts TI BASIC at its prompt.
    /// </summary>
    internal void Forget()
    {
        _calls.Reset();
        _following = false;
    }

    /// <inheritdoc/>
    public override string ThreadName => "GPL";

    /// <inheritdoc/>
    public override string Cpu => GplIsa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => GplIsa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None: what an instruction reads and writes are the TMS 9900's cycles.
    ///  </para>
    /// </remarks>
    public override ProcessorCycle LastCycle => default;

    /// <inheritdoc/>
    public override DebugFrame Frame => FrameAt((ushort)_fetched.ProgramCounter);

    /// <inheritdoc/>
    public override int StackPointer => ScratchpadStart | _host.Peek(SubroutineStackPointer);

    /// <inheritdoc/>
    /// <exception cref="InvalidOperationException">The interpreter is within an instruction.</exception>
    public override uint ProgramCounter
    {
        get => _fetched.ProgramCounter;
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException(
                    "GPL's PC can be set only between its instructions: step the GPL thread first.");
            }

            _host.NextGpl = (ushort)value;
            _fetched = FrameAt((ushort)value);
            _opcode = Peek(value);
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _following && _host.IsGplFetch;

    /// <inheritdoc/>
    public override bool InInstruction => !IsInstructionBoundary;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The first of the console's GROMs' header, as the bytes GPL works on are in the processor's memory.
    ///  </para>
    /// </remarks>
    public override (string Name, ushort Start, int Length) MemoryScope => ("GROM header", 0x0000, 0x10);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions => Bank.Regions;

    /// <inheritdoc/>
    public override byte Peek(uint address) => PeekByte((ushort)address) ?? 0;

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => Ti99GromArea.Grom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One of the TMS 9900's instructions.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        ulong before = Boundaries;
        _host.StepCycle();
        return Boundaries != before;
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => Peek(address) == CallOpcode
        ? ((uint)((Peek(address + 1) << 8) | Peek(address + 2)), 3)
        : null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    public override void Poke(uint address, byte value) =>
        throw new ArgumentException("The GROMs can't be written.", nameof(address));

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => false;

    /// <inheritdoc/>
    public override string KindAt(uint address) => PeekByte((ushort)address) is null ? "none" : "rom";

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;

    // A GROM drives 6 KB of its 8, and an emulated one all 8.
    private byte? PeekByte(ushort address)
    {
        int offset = address % Tmc0430.Space;
        // By index, as each fetch comes here and enumerating the list would allocate.
        IReadOnlyList<Tmc0430> groms = _host.Machine.Console.Bus.Groms;
        for (int index = 0; index < groms.Count; index++)
        {
            if (groms[index].Number == address / Tmc0430.Space)
            {
                ReadOnlySpan<byte> contents = groms[index].Contents;
                return offset < contents.Length ? contents[offset] : null;
            }
        }

        return null;
    }

    private DebugFrame FrameAt(ushort address)
    {
        DebugFrame frame = new() { ProgramCounter = address, StackPointer = StackPointer };
        frame[0] = address;
        frame[1] = _host.Peek(StatusByte);
        return frame;
    }
}
