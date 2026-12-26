// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Machines.Imsai;

namespace Retrocore.Hosting;

/// <summary>
///  The 8080 on the FIF's IFM board as a processor of its own beside the computer's.
/// </summary>
/// <remarks>
///  <para>
///   It runs a cycle after each of the computer's, so this view follows its instructions as they end, for its call stack,
///   whichever processor's view is stepping, but not during untracked runs. What belongs to the machine (its clock,
///   display, devices and input) is the computer's.
///  </para>
///  <para>
///   Its memory is the board's address space, read without side effects, with the window on the computer's memory at
///   <c>$8000</c>. The debugger writes only the board's RAM.
///  </para>
/// </remarks>
internal sealed partial class ImsaiFloppyDebugProcessor : DebugProcessorBase, IAreaScopedMemory, IBesideProcessor
{
    private const ushort RamStart = 0x0800;
    private const ushort RamLength = 0x0200;

    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);

    private readonly ImsaiDebugTarget _host;
    private readonly ImsaiFloppyController _controller;
    private readonly I8080Processor<ImsaiFloppyBus> _processor;
    private readonly InterruptedBoundaries _interrupted = new();
    private readonly Action _observe;
    private I8080Stepper<Core> _stepper;
    private bool _waited;

    /// <summary>
    ///  Creates the view and starts following the processor's instructions.
    /// </summary>
    /// <param name="host">The IMSAI.</param>
    /// <param name="controller">The FIF.</param>
    internal ImsaiFloppyDebugProcessor(ImsaiDebugTarget host, ImsaiFloppyController controller)
    {
        _host = host;
        _controller = controller;
        _processor = controller.Processor;
        _stepper = new(new Core(controller.Processor), this, is8085: false);
        Bank = new(
            "fif",
            ThreadName,
            [ImsaiFloppyArea.Controller],
            [(0x0000, 0x10000)],
            address => _processor.Bus.Peek(address),
            TryPoke,
            InstructionSet,
            address => CanPoke(address),
            ScopesAreas: true)
        {
            Regions =
            [
                new("Firmware", 0x0000, RamStart, "rom"),
                new("RAM", RamStart, RamLength, "ram"),
                new("Command port", 0x1400, 1, "io"),
                new("Command status", 0x1800, 1, "io"),
                new("FIB registers", 0x4000, 8, "io"),
                new("Window on the computer's memory", 0x8000, 0x8000, "ram")
            ]
        };

        _stepper.Begin();
        _observe = Observe;
        controller.Stepped = _observe;
        controller.WasReset = Forget;
    }

    /// <inheritdoc/>
    public bool ScopesAreas => true;

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <summary>
    ///  Gets the board's memory as a bank, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    /// <summary>
    ///  Detaches cycle tracking but leaves the reset observer attached.
    /// </summary>
    /// <returns>The controller processor's cycle count before the run.</returns>
    internal ulong PauseTracking()
    {
        _controller.Stepped = null;
        return _processor.CycleCount;
    }

    /// <summary>
    ///  Reattaches the observer and takes up tracking at the next boundary if the controller ran.
    /// </summary>
    /// <param name="before">The controller processor's cycle count before the run.</param>
    internal void ResumeTracking(ulong before)
    {
        _controller.Stepped = _observe;
        if (_processor.CycleCount == before) { return; }

        _stepper.Forget();
        _interrupted.Clear();
        _waited = _processor.IsWaiting;
        _stepper.Begin();
    }

    // After each of its cycles.
    private void Observe()
    {
        bool tracked = _stepper.InInstruction;
        _stepper.End();
        if (_stepper.InInstruction || (!tracked && !_processor.IsInstructionBoundary)) { return; }
        I8080Registers registers = _processor.Registers;

        // An interrupt out of HLT's wait comes back to a boundary not reached yet.
        if (tracked && _stepper.Acknowledged && !_waited) { _interrupted.Took(_stepper.Before.PC, _stepper.Before.SP); }
        if (!_processor.IsWaiting && !_interrupted.Returned(registers.PC, registers.SP)) { Boundaries++; }
        _waited = _processor.IsWaiting;
        _stepper.Begin();
    }

    // A reset leaves no calls, and the instruction at 0 next.
    private void Forget()
    {
        _stepper.Forget();
        _interrupted.Clear();
        _waited = false;
        Boundaries++;
        _stepper.Begin();
    }

    /// <inheritdoc/>
    public override string ThreadName => "FIF 8080";

    /// <inheritdoc/>
    public override string Cpu => I8080Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8080Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _processor.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => AltairDebugTarget.FrameOf(_processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _processor.Registers.SP;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _processor.Registers.PC;
        set
        {
            _processor.Registers = _processor.Registers with { PC = (ushort)value };
            _stepper.BeginAgain();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Halted, it is at one too, unlike the computer's, so that a step that halts it finishes at the wait.
    ///  </para>
    /// </remarks>
    public override bool IsInstructionBoundary => _processor.IsInstructionBoundary;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override bool IsIdle => _processor.IsWaiting;

    /// <inheritdoc/>
    public override bool InInstruction => !_processor.IsInstructionBoundary;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The board holds it by READY while a byte passes under the head, and while it waits for the computer's bus.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _processor.IsHeld;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _stepper.CallStack;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters => _host.UsedRegisters;

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("FIF's RAM", RamStart, 256);

    /// <inheritdoc/>
    public override byte Peek(uint address) => _processor.Bus.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => ImsaiFloppyArea.Controller;

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) => _host.PointsTo(register, value);

    /// <inheritdoc/>
    public override bool StepCycle()
    {
        _host.StepCycle();
        return _processor.FetchedOpcode;
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => I8080CallStack.CallAt(this, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    public override void Poke(uint address, byte value)
    {
        if (!TryPoke((ushort)address, value))
        {
            throw new ArgumentException($"${address:X4} is not the FIF's RAM.", nameof(address));
        }
    }

    private bool TryPoke(ushort address, byte value)
    {
        if (!CanPoke(address)) { return false; }
        _processor.Bus.Write(address, value);
        return true;
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => address is >= RamStart and < RamStart + RamLength;

    /// <inheritdoc/>
    public override string KindAt(uint address) => address switch
    {
        < RamStart => "rom",
        < RamStart + RamLength or >= 0x8000 => "ram",
        >= 0x4000 or (>= 0x1400 and < 0x1C00) => "io",
        _ => "none"
    };

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;
}
