// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine's captured state, from <see cref="IMachineState.Capture"/>. Each machine holds its own in a type of its
///  own; only the machine it came from can restore it.
/// </summary>
/// <remarks>
///  <para>
///   A state lives in memory and belongs to the machine object that captured it: it holds references to that
///   machine's drives and media, and is not serialized. Saving one to a file and loading it into another machine
///   would need a format of its own.
///  </para>
/// </remarks>
public abstract class MachineState
{
    private readonly object _machine;

    /// <summary>
    ///  Starts a captured state.
    /// </summary>
    /// <param name="machine">The machine it is captured from.</param>
    /// <param name="ticks">The machine clock's <see cref="IMachineClock.Ticks"/> at the capture.</param>
    protected MachineState(object machine, ulong ticks)
    {
        ArgumentNullException.ThrowIfNull(machine);
        _machine = machine;
        Ticks = ticks;
    }

    /// <summary>
    ///  Gets the machine clock's ticks at the capture.
    /// </summary>
    public ulong Ticks { get; }

    /// <summary>
    ///  Gets a state as the type its machine captures, checking that it came from that machine.
    /// </summary>
    /// <typeparam name="T">The machine's state type.</typeparam>
    /// <param name="state">The state to restore.</param>
    /// <param name="machine">The machine restoring it.</param>
    /// <returns>The state.</returns>
    /// <exception cref="ArgumentException"><paramref name="state"/> was captured from another machine.</exception>
    protected static T From<T>(MachineState state, object machine) where T : MachineState
    {
        ArgumentNullException.ThrowIfNull(state);
        return state is T typed && ReferenceEquals(state._machine, machine)
            ? typed
            : throw new ArgumentException("A state captured from this machine is required.", nameof(state));
    }
}
