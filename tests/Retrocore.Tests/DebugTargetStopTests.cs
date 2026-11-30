// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  How a debug target goes on while its CPU waits for something outside it, as the Model I's halted Z80 does: it
///  idles, and the run does not end.
/// </summary>
[TestClass]
public class DebugTargetStopTests
{
    /// <summary>
    ///  A Z80 that runs HALT waits there, idle, through traced and untraced cycles, without ending either.
    /// </summary>
    [TestMethod]
    public void HaltedZ80Idles()
    {
        byte[] system = new byte[0x3000];
        system[0] = 0x76;
        Trs80Machine machine = new(new Trs80Configuration(), new Trs80Roms(system, new byte[Trs80Roms.CharacterGeneratorSize]));
        IDebugTarget target = new Trs80DebugTarget(machine, revision: null);

        target.IsIdle.Should().BeFalse();
        for (int cycle = 0; cycle < 1000; cycle++) { target.StepCycle(); }
        target.IsIdle.Should().BeTrue("HALT waits for an interrupt");
        target.ProgramCounter.Should().Be(1, "a halted Z80 is at the instruction after its HALT");

        target.RunCycles(10_000);
        target.IsIdle.Should().BeTrue();
        target.IsInstructionBoundary.Should().BeTrue();
    }
}
