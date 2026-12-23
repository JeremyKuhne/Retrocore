// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  The base of every debugged processor: it implements <see cref="IDebugProcessor"/>, with abstract members for what
///  each processor must give and virtual members holding the defaults. A machine's own CPU is its
///  <see cref="DebugTargetBase"/>; another processor, such as the SoftCard's Z80, derives from this alone.
/// </summary>
internal abstract class DebugProcessorBase : DisposableBase, IDebugProcessor
{
    /// <inheritdoc/>
    public abstract byte Peek(uint address);

    /// <inheritdoc/>
    public abstract Enum ReadArea(uint address);

    /// <inheritdoc/>
    public virtual Enum WriteArea(uint address) => ReadArea(address);

    /// <inheritdoc/>
    public virtual Dictionary<object, bool>? Findings => null;

    /// <inheritdoc/>
    public abstract string ThreadName { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None; a processor a program can be launched on overrides it.
    ///  </para>
    /// </remarks>
    public virtual IProgramLoader? Loader => null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's memory as this CPU reads it, under the name <c>cpu</c> that expressions use for it.
    ///  </para>
    /// </remarks>
    public virtual IAddressSpace Memory => _memory ??= new ProcessorAddressSpace(this, "cpu", "The CPU's memory");

    private IAddressSpace? _memory;

    /// <inheritdoc/>
    public abstract string Cpu { get; }

    /// <inheritdoc/>
    public abstract InstructionSet InstructionSet { get; }

    /// <inheritdoc/>
    public virtual bool HasPorts => false;

    /// <inheritdoc/>
    public abstract DebugRegisters Registers { get; }

    /// <inheritdoc/>
    public abstract ProcessorCycle LastCycle { get; }

    /// <inheritdoc/>
    public virtual ReadOnlySpan<ProcessorCycle> StepCycles => [];

    /// <inheritdoc/>
    public abstract DebugFrame Frame { get; }

    /// <inheritdoc/>
    public abstract uint ProgramCounter { get; set; }

    /// <inheritdoc/>
    public virtual int StackPointer => Frame.StackPointer;

    /// <inheritdoc/>
    public virtual bool IsStackInPageOne => false;

    /// <inheritdoc/>
    public abstract bool IsInstructionBoundary { get; }

    /// <inheritdoc/>
    public virtual bool IsTakingInterrupt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The instruction set's address mask, as a stack pointer as wide as an address wraps within the address space;
    ///   a target whose stack pointer is narrower, as the 6502's page-one stack, overrides it.
    ///  </para>
    /// </remarks>
    public virtual int StackMask => (int)InstructionSet.AddressMask;

    /// <inheritdoc/>
    public virtual int InstructionSteps => 64;

    /// <inheritdoc/>
    public abstract bool InInstruction { get; }

    /// <inheritdoc/>
    public virtual bool IsIdle => false;

    /// <inheritdoc/>
    public virtual bool IsWaiting => IsIdle;

    /// <inheritdoc/>
    public virtual bool IsHeld => false;

    /// <inheritdoc/>
    public abstract IDebugCallStack CallStack { get; }

    /// <inheritdoc/>
    public abstract IReadOnlyList<string> UsedRegisters { get; }

    /// <inheritdoc/>
    public abstract (string Name, ushort Start, int Length) MemoryScope { get; }

    /// <summary>
    ///  Gets the named parts of the default <see cref="Memory"/>, the CPU's view of the machine's memory, which gives
    ///  them as its <see cref="IAddressSpace.Regions"/>: the memory scope alone by default. A processor whose
    ///  <see cref="Memory"/> is a bank, such as the SoftCard's Z80, has the bank's
    ///  <see cref="DebugMemoryBank.Regions"/> instead, and this is not read.
    /// </summary>
    public virtual IReadOnlyList<DebugRegion> Regions =>
        [new(MemoryScope.Name, MemoryScope.Start, MemoryScope.Length, "ram")];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A register at least as wide as an address points into the address space, masked to the instruction set's
    ///   address width; a narrower one points nowhere. A target whose registers hold addresses another way overrides
    ///   it.
    ///  </para>
    /// </remarks>
    public virtual int? PointsTo(IsaRegister register, long value) =>
        register.Bits >= InstructionSet.AddressBits ? (int)(value & InstructionSet.AddressMask) : null;

    /// <inheritdoc/>
    public abstract bool StepCycle();

    /// <inheritdoc/>
    public abstract (uint Target, int Length)? CallAt(uint address);

    /// <inheritdoc/>
    public abstract string? Trap(uint address);

    /// <inheritdoc/>
    public virtual IReadOnlyList<SystemCallSet> SystemCallSets => [];

    /// <inheritdoc/>
    public virtual SystemCall? SystemCall(uint address) => null;

    /// <inheritdoc/>
    public virtual string? DescribeSystemCall(uint address) => null;

    /// <inheritdoc/>
    public virtual string? SystemCallMade(in DebugFrame caller) => null;

    /// <inheritdoc/>
    public virtual string? SystemCallWord(ushort word) => null;

    /// <inheritdoc/>
    public virtual string? SystemCallAt(uint address, Func<uint, byte> peek) => null;

    /// <inheritdoc/>
    public virtual void SetBeamBreaks(IReadOnlyCollection<int> positions)
    {
    }

    /// <inheritdoc/>
    public virtual int? CycleBreak() => null;

    /// <inheritdoc/>
    public abstract void Poke(uint address, byte value);

    /// <inheritdoc/>
    public abstract bool CanPoke(uint address);

    /// <inheritdoc/>
    public abstract string KindAt(uint address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Nothing: a processor's view holds nothing of its own to release; a target overrides it.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
    }
}
