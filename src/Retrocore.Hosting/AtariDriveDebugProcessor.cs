// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using Retrocore.Machines.Atari;

namespace Retrocore.Hosting;

/// <summary>
///  The 6507 of an 810 or a 1050 (<see cref="IAtariDriveProcessor"/>) as a processor of its own beside the computer's.
/// </summary>
/// <remarks>
///  <para>
///   It runs at its own clock, 500 kHz in an 810 and 1 MHz in a 1050, in the computer's steps, so this view follows
///   its instructions as they end, for its call stack, whichever processor's view is running. What belongs to the
///   machine (its clock, display, devices and input) is the computer's.
///  </para>
///  <para>
///   Its memory is the drive's address space, read without side effects. The debugger writes only the RAM.
///  </para>
/// </remarks>
internal sealed class AtariDriveDebugProcessor : DebugProcessorBase, IAreaScopedMemory, IBesideProcessor
{
    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    // The most of the computer's cycles one of the drive's takes is a few; the bound only guards against a machine that
    // stops stepping its drives.
    private const int MaximumSteps = 64;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly AtariDebugTarget _host;
    private readonly IAtariDriveProcessor _drive;
    private readonly DebugCallStack _calls;
    private readonly bool _is1050;
    private ProcessorRegisters _before;
    private bool _wasBoundary;
    private bool _fetched;

    /// <summary>
    ///  Creates the view and starts following the drive's instructions.
    /// </summary>
    /// <param name="host">The Atari.</param>
    /// <param name="drive">The drive.</param>
    internal AtariDriveDebugProcessor(AtariDebugTarget host, IAtariDriveProcessor drive)
    {
        _host = host;
        _drive = drive;
        _is1050 = drive is Atari1050;
        _calls = new(address => drive.Peek(address));
        Area = (AtariDriveArea)drive.Number;
        ThreadName = $"Drive {drive.Number} 6507";
        Bank = new(
            $"drive{drive.Number}",
            ThreadName,
            [Area],
            [(0x0000, 0x10000)],
            address => drive.Peek(address),
            drive.Poke,
            InstructionSet,
            address => CanPoke(address),
            ScopesAreas: true)
        {
            Regions = _is1050
                ?
                [
                    new("RAM", 0x0000, 0x100, "ram"),
                    new("Stack, which is page zero again", 0x0100, 0x100, "ram"),
                    new("RIOT registers", 0x0280, 0x20, "io"),
                    new("WD2793", 0x0400, 0x04, "io"),
                    new("Firmware", 0xF000, 0x1000, "rom")
                ]
                :
                [
                    new("FD1771", 0x0000, 0x04, "io"),
                    new("Sector buffer", 0x0080, 0x80, "ram"),
                    new("RIOT RAM and the stack", 0x0180, 0x80, "ram"),
                    new("RIOT registers", 0x0380, 0x20, "io"),
                    new("Firmware", 0x0800, 0x0800, "rom")
                ]
        };

        Note();
        drive.Stepped = Observe;
    }

    /// <inheritdoc/>
    public bool ScopesAreas => true;

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <summary>
    ///  Gets the area that names the drive's memory.
    /// </summary>
    internal AtariDriveArea Area { get; }

    /// <summary>
    ///  Gets the drive's memory as a bank, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    private void Note()
    {
        _before = _drive.Registers;
        _wasBoundary = _drive.IsInstructionBoundary;
    }

    // After each of the drive's cycles: what it did to the calls. A reset leaves none.
    private void Observe()
    {
        bool isBoundary = _drive.IsInstructionBoundary;
        _fetched |= _drive.FetchedOpcode;
        if (_drive.IsResetting)
        {
            _calls.Reset();
        }
        else
        {
            _calls.Observe(_drive.LastCycle, _before, _drive.Registers, _wasBoundary, isBoundary);
        }

        if (isBoundary) { Boundaries++; }
        Note();
    }

    /// <inheritdoc/>
    public override string ThreadName { get; }

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _drive.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_drive.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _drive.Registers.StackPointer;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _drive.Registers.ProgramCounter;
        set
        {
            _drive.Registers = _drive.Registers with { ProgramCounter = (ushort)value };
            Note();
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _drive.IsInstructionBoundary;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Never: the 6507 has no interrupt pins.
    ///  </para>
    /// </remarks>
    public override bool IsTakingInterrupt => false;

    /// <inheritdoc/>
    public override bool InInstruction => !IsInstructionBoundary;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope =>
        ("Drive's work RAM", (ushort)(_is1050 ? 0x0080 : 0x0180), 0x80);

    /// <inheritdoc/>
    public override byte Peek(uint address) => _drive.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => Area;

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One of the drive's cycles: the computer's, ANTIC's DMA cycles one at a time, until the drive has run its next.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        ulong before = _drive.CycleCount;
        _fetched = false;
        for (int count = 0; count < MaximumSteps && _drive.CycleCount == before; count++)
        {
            if (!_host.RunDmaCycle()) { _host.StepCycle(); }
        }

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
        if (!_drive.Poke((ushort)address, value))
        {
            throw new ArgumentException($"${address:X4} is not the drive's RAM.", nameof(address));
        }
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => KindAt(address) == "ram";

    /// <inheritdoc/>
    public override string KindAt(uint address) => _drive.KindAt((ushort)address);

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;
}
