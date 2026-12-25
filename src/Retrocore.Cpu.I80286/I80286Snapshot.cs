// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  A complete processor state, including any instruction and bus cycle in progress.
/// </summary>
public readonly struct I80286Snapshot
{
    /// <summary>
    ///  The captured state.
    /// </summary>
    internal readonly I80286ExecutionState State;

    /// <summary>
    ///  Whether the snapshot was captured rather than defaulted.
    /// </summary>
    internal readonly bool IsInitialized;

    /// <summary>
    ///  Wraps a captured state.
    /// </summary>
    /// <param name="state">The state.</param>
    internal I80286Snapshot(in I80286ExecutionState state)
    {
        State = state;
        IsInitialized = true;
    }

    /// <summary>
    ///  Gets the elapsed clocks.
    /// </summary>
    public ulong ClockCount => State.ClockCount;

    /// <summary>
    ///  Gets the input lines.
    /// </summary>
    public I80286Signals Signals => State.Signals;
}
