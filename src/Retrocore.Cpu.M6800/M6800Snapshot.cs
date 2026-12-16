// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  A captured MC6800 or MC6801 state, excluding the caller-owned bus.
/// </summary>
public readonly struct M6800Snapshot
{
    /// <summary>
    ///  The complete captured state.
    /// </summary>
    internal readonly M6800ExecutionState State;

    /// <summary>
    ///  Whether this snapshot contains captured state.
    /// </summary>
    internal readonly bool IsInitialized;

    /// <summary>
    ///  Wraps a captured state.
    /// </summary>
    /// <param name="state">The state to capture.</param>
    /// <param name="model">The model of the processor it was captured from.</param>
    internal M6800Snapshot(M6800ExecutionState state, M6800Model model)
    {
        State = state;
        Model = model;
        IsInitialized = true;
    }

    /// <summary>
    ///  Gets the model of the processor the state was captured from, the only model it restores into; an empty
    ///  snapshot, which restores into neither, reports <see cref="M6800Model.Mc6800"/>.
    /// </summary>
    public M6800Model Model { get; }

    /// <summary>
    ///  Gets the architectural registers.
    /// </summary>
    public M6800Registers Registers => State.Registers;

    /// <summary>
    ///  Gets elapsed processor cycles.
    /// </summary>
    public ulong CycleCount => State.CycleCount;

    /// <summary>
    ///  Gets the asserted input lines.
    /// </summary>
    public M6800Signals Signals => State.Signals;
}
