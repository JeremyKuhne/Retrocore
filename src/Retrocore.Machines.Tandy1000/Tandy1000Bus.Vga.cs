// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

// The VGA in a slot. The rest of the board gives a cycle its wait states when the byte moves, but the card says when it is
// ready by holding a line.
public sealed partial class Tandy1000Bus
{
    private int _vgaDots;

    /// <summary>
    ///  Gets whether the card holds the CPU's cycle.
    /// </summary>
    internal bool IsHeld => _vga is { IsReady: false };

    /// <summary>
    ///  Shows the card a clock of the CPU's, before <see cref="Tick"/>. Its cycle starts in T2.
    /// </summary>
    /// <param name="vga">The card.</param>
    /// <param name="state">The CPU's bus state.</param>
    /// <param name="cycle">Its bus cycle.</param>
    /// <param name="address">The cycle's address.</param>
    /// <param name="data">The byte that a write drives.</param>
    internal static void SelectVga(Vga vga, I8086BusState state, I8086BusCycle cycle, uint address, byte data)
    {
        if (state == I8086BusState.T2
            && cycle is I8086BusCycle.Fetch or I8086BusCycle.MemoryRead or I8086BusCycle.MemoryWrite
            && vga.AreaAt(address) == PcMemoryArea.Video)
        {
            vga.SelectMemory(address, cycle == I8086BusCycle.MemoryWrite ? data : null);
        }
    }

    // The card has its own oscillators, and takes steps of a 4.77 MHz clock, at either of the CPU's speeds.
    private void AdvanceVga(Vga vga, int dots)
    {
        _vgaDots += dots;
        if (_vgaDots < Tandy1000Timing.DotsPerSlowClock) { return; }
        _vgaDots -= Tandy1000Timing.DotsPerSlowClock;
        vga.Clock();
        if (FixedDisks is not null) { return; }
        Interrupts.SetRequest(ChannelLine, vga.InterruptRequests != 0 || Midi is { InterruptRequests: not 0 });
    }
}
