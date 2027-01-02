// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Taking the machine's state, and starting from one.
internal sealed partial class MachineHost
{
    /// <summary>
    ///  Gets why the machine's state cannot be saved, or null when it can.
    /// </summary>
    internal string? StateRefusal
    {
        get
        {
            using (Gate()) { return SavedState.Refusal(_target); }
        }
    }

    /// <summary>
    ///  Takes the machine's state as it is now.
    /// </summary>
    /// <param name="machine">The machine's id, or null.</param>
    /// <param name="screen">The picture on its screen, as a PNG.</param>
    /// <param name="place">Whether it is where the machine is as it is closed.</param>
    /// <param name="beforeLoad">Whether it is taken as another state is loaded.</param>
    /// <returns>The state, not yet written.</returns>
    /// <exception cref="Machines.States.SaveStateException">The machine's state cannot be saved yet.</exception>
    internal SavedState TakeState(string? machine, ReadOnlyMemory<byte> screen, bool place = false, bool beforeLoad = false)
    {
        using (Gate())
        {
            return SavedState.Of(_target, machine, MachineConfiguration.Capture(_target), screen, Paused, place, beforeLoad, off: !Running);
        }
    }

    /// <summary>
    ///  Refuses a state saved with other ROMs than the machine's.
    /// </summary>
    /// <param name="state">The state.</param>
    /// <exception cref="Machines.States.SaveStateException">The ROMs differ.</exception>
    internal void CheckRoms(SavedState state)
    {
        using (Gate()) { state.CheckRoms(_target); }
    }

    /// <summary>
    ///  Puts a state in the machine, which has not started yet, so it goes on from there when it does.
    /// </summary>
    /// <param name="state">The state.</param>
    /// <exception cref="Machines.States.SaveStateException">
    ///  The state does not fit the machine, which is then of no use.
    /// </exception>
    internal void LoadState(SavedState state)
    {
        using (Gate())
        {
            state.Load(_target);
            ulong cycles = _target.CycleCount;
            Volatile.Write(ref _publishedCycles, cycles);
            _measureCycles = cycles;
            _paceAgain = true;
            Paused = state.Paused;
            _holdAt = Paused ? cycles : ulong.MaxValue;
            RefreshHardwareCache();
        }

        CommitOff();
    }
}
