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
    /// <param name="budget">The maximum guest cycles.</param>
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
        ulong start = target.CycleCount;
        int skipped = 0;
        while (!done())
        {
            ulong elapsed = target.CycleCount - start;
            if (elapsed >= budget)
            {
                Assert.Fail($"{description} was not reached within {budget:N0} guest cycles.");
            }

            int work = (int)Math.Min((ulong)checkInterval, budget - elapsed);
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
