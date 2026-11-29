// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;

namespace Retrocore.Tests;

/// <summary>
///  Runs a media-loading test until its condition, with independent Skip defaults for tape and disk.
/// </summary>
internal static class MediaRun
{
    /// <summary>
    ///  Runs until the condition holds, or fails when the guest-cycle budget is spent.
    /// </summary>
    /// <param name="target">The machine and its media.</param>
    /// <param name="done">The observable completion condition.</param>
    /// <param name="budget">
    ///  The most machine time to run, given as cycles at the target's ClockHertz. A machine with its own clock, whose CPU
    ///  stalls for DMA as the Atari's does or changes speed as the CoCo's does, counts it in its machine ticks.
    /// </param>
    /// <param name="description">What the machine must reach.</param>
    /// <param name="tape">The tape mode, defaulting to Skip.</param>
    /// <param name="disk">The disk mode, defaulting to Skip.</param>
    /// <param name="checkInterval">The most guest cycles between completion checks.</param>
    /// <returns>The number of actual Skip transitions.</returns>
    internal static int Until(
        IDebugTarget target,
        Func<bool> done,
        ulong budget,
        string description,
        MediaSpeed tape = MediaSpeed.Skip,
        MediaSpeed disk = MediaSpeed.Skip,
        int checkInterval = 32_768)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(checkInterval);
        MediaSpeedPolicy speed = new(target);
        speed.Apply((tape, disk));
        ulong ticks = budget;
        if (target.HasOwnMachineClock)
        {
            ticks = (ulong)Math.Ceiling(budget * (target.MachineHertz / target.ClockHertz));
        }

        ulong start = target.MachineTicks;
        int skipped = 0;
        while (!done())
        {
            ulong elapsed = target.MachineTicks - start;
            if (elapsed >= ticks)
            {
                Assert.Fail($"{description} was not reached within {budget:N0} guest cycles of machine time.");
            }

            // CPU cycles take at least a tick each, so a batch of the ticks left can only end the budget.
            int work = (int)Math.Min((ulong)checkInterval, ticks - elapsed);
            int batch = speed.MaySkip ? 256 : work;
            ulong before = target.CycleCount;
            while (work > 0)
            {
                int cycles = Math.Min(batch, work);
                if (speed.RunCycles(cycles) is not null) { skipped++; }
                work -= cycles;
            }

            if (target.CycleCount == before && !done())
            {
                Assert.Fail($"{description} was not reached: the machine did not advance.");
            }
        }

        return skipped;
    }
}
