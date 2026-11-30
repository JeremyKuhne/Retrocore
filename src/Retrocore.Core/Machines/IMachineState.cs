// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine whose whole state can be captured and restored: its CPU, chips, memory and timing, so that running on
///  from a restore repeats, cycle for cycle, what running on from the capture did.
/// </summary>
/// <remarks>
///  <para>
///   Media are not captured. A capture notes the medium in each drive, the cassette recorder included, and its
///   version, and a restore refuses if any has changed since, by being swapped, ejected, reinserted, written or
///   write-protected. So a capture made while a tape records refuses to restore once the recording has gone on.
///  </para>
///  <para>
///   A restore takes the machine's clock back to the capture's ticks, and the keyboard back to the keys held and
///   queued to type then. What the machine sent out, such as a printer's output, stays sent, and the host's settings
///   stay as they are.
///  </para>
/// </remarks>
public interface IMachineState
{
    /// <summary>
    ///  Captures the machine's state.
    /// </summary>
    /// <returns>The state, which only this machine can restore.</returns>
    /// <exception cref="NotSupportedException">The machine has a device whose state is not captured yet.</exception>
    MachineState Capture();

    /// <summary>
    ///  Restores a state captured from this machine.
    /// </summary>
    /// <param name="state">A state from <see cref="Capture"/>.</param>
    /// <exception cref="ArgumentException"><paramref name="state"/> was captured from another machine.</exception>
    /// <exception cref="InvalidOperationException">A medium has changed since the capture.</exception>
    void Restore(MachineState state);
}
