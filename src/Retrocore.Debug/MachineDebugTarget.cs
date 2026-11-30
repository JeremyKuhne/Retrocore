// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Debug;

/// <summary>
///  The members of a debug target that are the same on every machine, read through the machine's capabilities, and
///  its stepping, through a stepper for its kind of CPU.
/// </summary>
/// <remarks>
///  <para>
///   A target derives from it and implements <see cref="IDebugTarget"/>: the public members here implement theirs, and
///   the target overrides the virtual ones where its machine differs.
///  </para>
/// </remarks>
/// <typeparam name="TStepper">
///  The stepper, a struct whose type arguments are structs too, so this code is compiled for each target, and the
///  stepper's <c>Step</c> and <c>Run</c> can be inlined into this class's <c>StepCycle</c> and <c>RunCycles</c>;
///  generic over the machine, a class, it would be shared by every target. The machine is held through its
///  capabilities, which are not used each cycle.
/// </typeparam>
internal abstract class MachineDebugTarget<TStepper> where TStepper : struct, IStepper
{
    private readonly IMachine _machine;
    private readonly IMachineClock _clock;
    private readonly IMachineLifecycle _lifecycle;
    private readonly IKeyboard _keyboard;
    private readonly IMemoryInspection _memory;
    private TStepper _stepper;
    private bool _resetPending;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <remarks>
    ///  <para>
    ///   The target's constructor then creates its <see cref="Stepper"/>, which follows calls through the target's
    ///   memory.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The machine lacks one of the capabilities a target needs.</exception>
    protected MachineDebugTarget(IMachine machine)
    {
        ArgumentNullException.ThrowIfNull(machine);
        _machine = machine;
        _clock = machine as IMachineClock ?? throw Missing(nameof(IMachineClock));
        _lifecycle = machine as IMachineLifecycle ?? throw Missing(nameof(IMachineLifecycle));
        _keyboard = machine as IKeyboard ?? throw Missing(nameof(IKeyboard));
        _memory = machine as IMemoryInspection ?? throw Missing(nameof(IMemoryInspection));
    }

    /// <summary>
    ///  Gets the stepper, to run it in a machine's own way, as a tape boot does.
    /// </summary>
    protected ref TStepper Stepper => ref _stepper;

    /// <inheritdoc cref="IDebugTarget.Clock"/>
    public IMachineClock Clock => _clock;

    /// <inheritdoc cref="IDebugTarget.MemoryInspection"/>
    public IMemoryInspection MemoryInspection => _memory;

    /// <inheritdoc cref="IDebugTarget.ClockHertz"/>
    public int ClockHertz => _clock.ReferenceHertz;

    /// <inheritdoc cref="IDebugTarget.CycleCount"/>
    public ulong CycleCount => _stepper.CycleCount;

    /// <inheritdoc cref="IDebugTarget.IsInstructionBoundary"/>
    public virtual bool IsInstructionBoundary => _stepper.IsInstructionBoundary;

    /// <inheritdoc cref="IDebugTarget.IsIdle"/>
    public bool IsIdle => _stepper.IsIdle;

    /// <inheritdoc cref="IDebugTarget.InInstruction"/>
    public bool InInstruction => _stepper.InInstruction;

    /// <inheritdoc cref="IDebugTarget.CallStack"/>
    public IDebugCallStack CallStack => _stepper.CallStack;

    /// <inheritdoc cref="IDebugTarget.MaximumKey"/>
    public virtual int MaximumKey => _keyboard.MaximumCode;

    /// <inheritdoc cref="IDebugTarget.PendingKeys"/>
    public virtual int? PendingKeys => _keyboard.Pending;

    /// <summary>
    ///  Gets the kind of reset <see cref="Reset"/> does: the machine's reset key, or a power-on where it has none.
    /// </summary>
    protected virtual ResetKind ResetKind => ResetKind.Warm;

    /// <inheritdoc cref="IDebugMemory.Peek"/>
    public byte Peek(ushort address) => _machine.Peek(address);

    /// <inheritdoc cref="IDebugMemory.ReadArea"/>
    public virtual Enum ReadArea(ushort address) => _memory.ReadArea(address);

    /// <inheritdoc cref="IDebugTarget.CanPoke"/>
    public bool CanPoke(ushort address) => _memory.CanPoke(address);

    /// <inheritdoc cref="IDebugTarget.Poke"/>
    public void Poke(ushort address, byte value) => _memory.Poke(address, value);

    /// <inheritdoc cref="IDebugTarget.StepCycle"/>
    public bool StepCycle() => _stepper.Step();

    /// <inheritdoc cref="IDebugTarget.RunCycles"/>
    public virtual void RunCycles(int cycles) => _stepper.Run(cycles);

    /// <inheritdoc cref="IDebugTarget.Key"/>
    public virtual bool Key(int code) => _keyboard.Type(code);

    /// <inheritdoc cref="IDebugTarget.Reset"/>
    public virtual void Reset()
    {
        _lifecycle.Reset(ResetKind);
        _resetPending = true;
    }

    /// <inheritdoc cref="IDebugTarget.TakeResetStop"/>
    public bool TakeResetStop()
    {
        if (!_resetPending || !IsInstructionBoundary || !_lifecycle.AtResetEntry) { return false; }
        _resetPending = false;
        return true;
    }

    private static ArgumentException Missing(string capability) =>
        new($"The machine has no {capability}, which a debug target needs.", "machine");
}
