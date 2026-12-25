// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  A complete processor state, including any instruction and bus cycle in progress.
/// </summary>
public readonly struct I8086Snapshot
{
    /// <summary>
    ///  The captured state.
    /// </summary>
    internal readonly I8086ExecutionState State;

    /// <summary>
    ///  Whether the snapshot was captured rather than defaulted.
    /// </summary>
    internal readonly bool IsInitialized;

    /// <summary>
    ///  Wraps a captured state.
    /// </summary>
    /// <param name="model">The processor it came from.</param>
    /// <param name="state">The state.</param>
    internal I8086Snapshot(I8086Model model, I8086ExecutionState state)
    {
        Model = model;
        State = state;
        IsInitialized = true;
    }

    /// <summary>
    ///  Gets the processor that was captured, an 8088 or an 8086.
    /// </summary>
    public I8086Model Model { get; }

    /// <summary>
    ///  Gets the elapsed clocks.
    /// </summary>
    public ulong ClockCount => State.ClockCount;

    /// <summary>
    ///  Gets the input lines.
    /// </summary>
    public I8086Signals Signals => State.Signals;
}
