// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  A Macintosh with LocalTalk that has started from a disk with a loop, whose managers a test calls, and its end of
///  the cable.
/// </summary>
internal sealed class MacTestStation
{
    /// <summary>
    ///  Starts a Macintosh.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="cable">The cable, as the ends of all that are on it.</param>
    /// <param name="modules">The ROM's modules whose routines are checked against their contracts.</param>
    public MacTestStation(string id, List<MacTestLocalTalk> cable, string[] modules)
    {
        Machine = MacRoms.LoadMachine(MacRomSources.Model(id));
        Cable = new(cable);
        cable.Add(Cable);
        Machine.Bus.ConnectLocalTalk(Cable);

        // The one that is left out returns to its caller's caller.
        Checker = new(
            Machine,
            MacRomSources.Assembled(id),
            MacRomSources.Entries(id, modules)
                .Except(["ReturnToPascal"])
                .ToDictionary(name => name, _ => 7));

        Machine.Bus.Drives.Internal.Insert(MacSeRomSourceTests.LoopDisk());
        Checker.RunFor(6 * MacintoshMachine.ClocksPerSecond);
        MacSeRomSourceTests.RunToProgram(Machine, Checker);
        Calls = new(Machine, Checker);
        Checker.Step();
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    public MacintoshMachine Machine { get; }

    /// <summary>
    ///  Gets the machine's end of the cable.
    /// </summary>
    public MacTestLocalTalk Cable { get; }

    /// <summary>
    ///  Gets the check of the routines' contracts, which runs the machine.
    /// </summary>
    public MacRomContractChecker Checker { get; }

    /// <summary>
    ///  Gets the calls to the machine's managers.
    /// </summary>
    public MacManagerCalls Calls { get; }

    /// <summary>
    ///  Has another run whenever this one's box looks at the cable, for as long as this one has.
    /// </summary>
    /// <param name="other">The other.</param>
    public void RunBeside(MacTestStation other)
    {
        ulong start = Machine.Clock;
        ulong otherStart = other.Machine.Clock;
        other.Cable.Looking = null;
        Cable.Looking = () =>
        {
            while (other.Machine.Clock - otherStart < Machine.Clock - start)
            {
                other.Checker.Step();
            }
        };
    }
}
