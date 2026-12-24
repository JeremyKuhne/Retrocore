// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Tests;

/// <summary>
///  Runs drives on a serial bus in the order <c>C64Machine.StepSerialDevices</c> does, on a clock of its own where a
///  microsecond is 1,000: each drive's access lands at the end of its microsecond, and its port samples the bus half a
///  microsecond, 500, before.
/// </summary>
/// <param name="bus">The bus.</param>
/// <param name="drives">The drives, in the order each microsecond runs them.</param>
internal sealed class SerialDriveClock(SerialBus bus, params Cbm1541[] drives)
{
    /// <summary>
    ///  Gets when the last microsecond's accesses landed.
    /// </summary>
    public long Access { get; private set; }

    /// <summary>
    ///  Runs each drive one microsecond.
    /// </summary>
    public void Step()
    {
        Access += 1_000;
        bus.Time = Access;
        bus.ReadTime = Access - 500;
        foreach (Cbm1541 drive in drives) { drive.StepCycle(); }
    }

    /// <summary>
    ///  Runs past a drive's reset and the first instructions of its ROM: the reset's 7 cycles and, on
    ///  <see cref="SerialBusTests"/>'s ROM, 18 more, after which each drive waits with ATNA set or clear.
    /// </summary>
    public void Settle()
    {
        for (int cycle = 0; cycle < 40; cycle++) { Step(); }
    }
}
