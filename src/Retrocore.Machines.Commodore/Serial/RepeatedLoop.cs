// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  Finds the loop that a drive's firmware waits in: its processor and RAM are as they were some cycles before, and
///  nothing outside them was read or changed that could make the next turn differ before the chips' next event.
/// </summary>
/// <param name="ramSize">The bytes of the drive's RAM.</param>
internal sealed class RepeatedLoop(int ramSize)
{
    // Long enough to see the DOS's 446-cycle idle loop, also after an odd number of cycles at two a microsecond, but not
    // to wait out much of the next IRQ period.
    private const int LongestLoop = 1024;

    private readonly byte[] _markedRam = new byte[ramSize];
    private long _markCycle = -1;
    private long _horizon;
    private ProcessorRegisters _markedRegisters;

    /// <summary>
    ///  Gets whether there is a state to compare with, which <see cref="Forget"/> drops.
    /// </summary>
    internal bool IsMarked => _markCycle >= 0;

    /// <summary>
    ///  Gets the cycles of a turn of the loop last found.
    /// </summary>
    internal long Period { get; private set; }

    /// <summary>
    ///  Gets the cycles after the loop was found that end before the chips' next event.
    /// </summary>
    internal long Remaining { get; private set; }

    /// <summary>
    ///  Starts again, as something happened that a turn of the loop need not repeat.
    /// </summary>
    internal void Forget() => _markCycle = -1;

    /// <summary>
    ///  Compares the drive with an earlier state, or keeps this one to compare with later.
    /// </summary>
    /// <param name="clock">The chips' clock.</param>
    /// <param name="registers">The processor's registers, between two instructions.</param>
    /// <param name="ram">The RAM.</param>
    /// <returns>Whether the drive is where it was <see cref="Period"/> cycles before.</returns>
    internal bool Repeats(CycleClock clock, in ProcessorRegisters registers, ReadOnlySpan<byte> ram)
    {
        long now = clock.Cycles;
        if (!IsMarked || now - _markCycle > LongestLoop || now >= _horizon)
        {
            long horizon = clock.NextEvent;
            if (horizon <= now + 1)
            {
                Forget();
                return false;
            }

            _markCycle = now;
            _horizon = horizon;
            _markedRegisters = registers;
            ram.CopyTo(_markedRam);
            return false;
        }

        if (registers.ProgramCounter != _markedRegisters.ProgramCounter
            || registers.Accumulator != _markedRegisters.Accumulator
            || registers.X != _markedRegisters.X
            || registers.Y != _markedRegisters.Y
            || registers.StackPointer != _markedRegisters.StackPointer
            || registers.Status != _markedRegisters.Status
            || now + 1 >= _horizon
            || !ram.SequenceEqual(_markedRam))
        {
            return false;
        }

        // No timer event was reached, and the elapsed timer counts cannot affect another turn until the horizon: the
        // firmware didn't read them.
        Period = now - _markCycle;
        Remaining = _horizon - now - 1;
        Forget();
        return true;
    }
}
