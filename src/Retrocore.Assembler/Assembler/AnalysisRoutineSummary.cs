// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  What a routine does to its caller's registers and flags on every return the analysis followed: which it keeps,
///  which it changes, with an instruction that changes each, and which are unknown, as after a call the analysis
///  could not follow.
/// </summary>
/// <remarks>
///  <para>
///   Registers are bits of <see cref="Isa.IsaDescription.EffectRegisters"/> without parts; flags are bits of the
///   flags register. A register is kept when, on every return, it holds the value it had on entry, as one saved
///   with a push and restored with a pull does.
///  </para>
/// </remarks>
internal sealed record AnalysisRoutineSummary
{
    /// <summary>
    ///  Gets the registers kept, as bits.
    /// </summary>
    public uint KeptRegisters { get; init; }

    /// <summary>
    ///  Gets the flags kept, as bits of the flags register.
    /// </summary>
    public byte KeptFlags { get; init; }

    /// <summary>
    ///  Gets the registers whose value at a return is not known, as bits: neither kept nor surely changed.
    /// </summary>
    public uint UnknownRegisters { get; init; }

    /// <summary>
    ///  Gets the flags whose value at a return is not known.
    /// </summary>
    public byte UnknownFlags { get; init; }

    /// <summary>
    ///  Gets whether the routine does to the stack what the analysis cannot follow, as pulling its own return
    ///  address, as one that reads inline data after its call does, or moving the stack pointer, as one that saves
    ///  its caller's registers under the return address does; its callers cannot be followed past the call.
    /// </summary>
    public bool ChangesCallerStack { get; init; }

    /// <summary>
    ///  Gets whether an unexamined effect or continuation can reach beyond the immediate caller's frame.
    /// </summary>
    internal bool UnboundedStackEffect { get; init; }

    /// <summary>
    ///  Gets the registers, by bit, that may hold an address in the stack at a return, as after <c>ADD HL,SP</c>, so
    ///  a caller's write through one may land in its own stack.
    /// </summary>
    public uint StackAddresses { get; init; }

    /// <summary>
    ///  Gets whether a path to a return writes through a pointer or an index, so a caller holding an address in its
    ///  stack, as after <c>TSX</c>, cannot know that the routine leaves its stack alone.
    /// </summary>
    public bool WritesThroughPointers { get; init; }

    /// <summary>
    ///  Gets whether the routine may change assembled bytes that its caller could later execute.
    /// </summary>
    public bool MayChangeCode { get; init; }

    /// <summary>
    ///  Gets, for each register and flag some path to a return surely changes, the address of an instruction that
    ///  changes it: registers by bit, then flags at 32 plus their bit; one missing is changed where the paths disagree.
    /// </summary>
    public IReadOnlyDictionary<int, ushort> ChangedAt { get; init; } = new Dictionary<int, ushort>();

    /// <summary>
    ///  Gets whether the analysis reached a return.
    /// </summary>
    public bool Returns { get; init; }

    /// <summary>
    ///  Gets why some path could not be followed, such as an indirect jump, or null when every path was; the
    ///  summary then describes only the returns it reached.
    /// </summary>
    public string? Incomplete { get; init; }

    /// <summary>
    ///  Gets where the first path that could not be followed stopped.
    /// </summary>
    public ushort IncompleteAt { get; init; }

    /// <summary>
    ///  Gets whether a path ended at a break, which may come back, as an Apple III SOS call does, so a routine that
    ///  does not return otherwise is not known never to.
    /// </summary>
    public bool Breaks { get; init; }

    /// <summary>
    ///  Gets whether the summary comes from the routine's documentation rather than its code.
    /// </summary>
    public bool Documented { get; init; }

    /// <summary>
    ///  Gets the ways each conditional branch, call and return the analysis reached went, by address: bit 0 for
    ///  not taken, bit 1 for taken.
    /// </summary>
    internal IReadOnlyDictionary<ushort, int> Conditions { get; init; } = new Dictionary<ushort, int>();

    /// <summary>
    ///  Gets the addresses of the instructions the analysis reached.
    /// </summary>
    internal IReadOnlySet<ushort> Visited { get; init; } = new HashSet<ushort>();

    /// <summary>
    ///  Gets the known targets whose assembled status affected indexed-write analysis.
    /// </summary>
    internal IReadOnlyCollection<ushort> IndexedWriteTargets { get; init; } = [];

    /// <summary>
    ///  Gets the conditional branches, calls and returns that always go one way, by address: true for always taken,
    ///  false for never.
    /// </summary>
    internal IReadOnlyDictionary<ushort, bool> FixedConditions => Conditions
        .Where(pair => pair.Value != 3)
        .ToDictionary(pair => pair.Key, pair => pair.Value == 2);
}
