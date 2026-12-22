// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using Retrocore.Machines.Apple2;

namespace Retrocore.Hosting;

/// <summary>
///  The 65C02 of the Apple II's 3.5 controller (<see cref="Apple2SuperDriveCard"/>) as a processor of its own beside the
///  host's.
/// </summary>
/// <remarks>
///  <para>
///   It runs in the host's cycles, two of its own to each, so this view follows its instructions as they end, for its
///   call stack, whichever processor's view is running. What belongs to the machine (its clock, display, devices and
///   input) is the host's.
///  </para>
///  <para>
///   Its memory is the card's address space, read without side effects: the I/O page reads as the RAM under it. The
///   debugger writes only the RAM.
///  </para>
/// </remarks>
internal sealed class SuperDriveDebugProcessor : DebugProcessorBase, IAreaScopedMemory, IBesideProcessor
{
    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;
    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly IDebugTarget _host;
    private readonly DebugCallStack _calls;
    private ProcessorRegisters _before;
    private bool _wasBoundary;
    private bool _fetched;

    /// <summary>
    ///  Creates the view and starts following the card's instructions.
    /// </summary>
    /// <param name="host">The Apple II.</param>
    /// <param name="card">The card.</param>
    internal SuperDriveDebugProcessor(IDebugTarget host, Apple2SuperDriveCard card)
    {
        _host = host;
        Card = card;
        _calls = new(address => card.Ram[address]);
        Bank = new(
            "disk35",
            ThreadName,
            [SuperDriveMemoryArea.Card],
            [(0x0000, 0x10000)],
            address => Peek(address),
            card.Poke,
            InstructionSet,
            Apple2SuperDriveCard.IsRam,
            ScopesAreas: true)
        {
            Regions =
            [
                new("Zero page", 0x0000, 0x100, "ram"),
                new("Stack", 0x0100, 0x100, "ram"),
                new("SWIM, head select and light", 0x0A00, 0x100, "io"),
                new("Track cache", 0x1000, 0x2400, "ram"),
                new("The host's slot page", 0x7B00, 0x100, "ram"),
                new("The host's $CC00-$CFFF", 0x7C00, 0x400, "ram"),
                new("Firmware", 0x8000, 0x8000, "rom")
            ]
        };

        Note();
        card.Stepped = Observe;
    }

    /// <inheritdoc/>
    public bool ScopesAreas => true;

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <summary>
    ///  Gets the card.
    /// </summary>
    internal Apple2SuperDriveCard Card { get; }

    /// <summary>
    ///  Gets the card's memory as a bank, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    private void Note()
    {
        _before = Card.Processor.Registers;
        _wasBoundary = Card.Processor.IsInstructionBoundary;
    }

    // After each of the card's cycles: what it did to the calls. A reset leaves none.
    private void Observe()
    {
        bool isBoundary = Card.Processor.IsInstructionBoundary;
        _fetched |= Card.Processor.FetchedOpcode;
        if (Card.Processor.IsResetting)
        {
            _calls.Reset();
        }
        else
        {
            _calls.Observe(Card.Processor.LastCycle, _before, Card.Processor.Registers, _wasBoundary, isBoundary);
        }

        if (isBoundary && !IsIdle) { Boundaries++; }
        Note();
    }

    /// <inheritdoc/>
    public override string ThreadName => "3.5 controller 65C02";

    /// <inheritdoc/>
    public override string Cpu => Card.Processor.Variant.ToString();

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(Card.Processor.Variant);

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => Card.Processor.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(Card.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => Card.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => Card.Processor.Registers.ProgramCounter;
        set
        {
            Card.Processor.Registers = Card.Processor.Registers with { ProgramCounter = (ushort)value };
            Note();
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => Card.Processor.IsInstructionBoundary && !IsIdle;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => Card.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override bool IsIdle => Card.Processor.IsWaiting;

    /// <inheritdoc/>
    public override bool IsWaiting => Card.Processor.IsWaiting;

    /// <inheritdoc/>
    public override bool InInstruction => !IsInstructionBoundary;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Card's zero page", 0, 0x100);

    /// <inheritdoc/>
    public override byte Peek(uint address) => Card.Processor.Bus.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => SuperDriveMemoryArea.Card;

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One of the host's cycles, which is a few of the card's: it does not go past the end of an instruction.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        _fetched = false;
        _host.Processor.StepCycle();
        return _fetched;
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    public override void Poke(uint address, byte value)
    {
        if (!Card.Poke((ushort)address, value))
        {
            throw new ArgumentException($"${address:X4} is not the 3.5 controller's RAM.", nameof(address));
        }
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => Apple2SuperDriveCard.IsRam((ushort)address);

    /// <inheritdoc/>
    public override string KindAt(uint address) =>
        address >= 0x8000 ? "rom" : Apple2SuperDriveCard.IsRam((ushort)address) ? "ram" : "io";

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;
}
