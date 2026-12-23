// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Imsai;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI 8080 under the debugger: its launch options, and the front panel's RUN, which the target presses for the
///  user at power-on and after RESET.
/// </summary>
[TestClass]
public sealed class ImsaiDebugTargetTests
{
    /// <summary>
    ///  A launch's options reach the machine, and its defaults are 64 KB, 9600 baud and the switches down.
    /// </summary>
    [TestMethod]
    public void LaunchTakesItsOptions()
    {
        ImsaiConfiguration defaults = ImsaiDebugTarget.Launch([]).Machine.Configuration;
        (defaults.RamKilobytes, defaults.BaudRate, defaults.Switches, defaults.UpperCase).Should().Be((64, 9600, 0, false));

        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject
        {
            ["ramKilobytes"] = 4,
            ["baudRate"] = 75,
            ["switches"] = 0x5A00,
            ["upperCase"] = true
        });

        ImsaiConfiguration set = target.Machine.Configuration;
        (set.RamKilobytes, set.BaudRate, set.Switches, set.UpperCase).Should().Be((4, 75, 0x5A00, true));
        target.Hardware().Select(row => row.Id).Should().Equal("model", "memory", "serial", "terminal", "panel");

        Action tooMuch = () => ImsaiDebugTarget.Launch(new JsonObject { ["ramKilobytes"] = 65 });
        tooMuch.Should().Throw<ArgumentException>().WithMessage("RAM must be 1 to 64 KB.");
    }

    /// <summary>
    ///  The machine powers up and resets stopped, so the target presses RUN: a program runs after the launch, and
    ///  again after a reset.
    /// </summary>
    [TestMethod]
    public void TheTargetPressesRunAtPowerOnAndAfterReset()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch([]);

        // INR A / JMP 0.
        target.Load(0, [0x3C, 0xC3, 0x00, 0x00]);
        target.RunCycles(1_500);
        target.Machine.Processor.Registers.A.Should().BeGreaterThan(50);

        target.Reset();
        target.Machine.FrontPanel.Running.Should().BeTrue();
        target.ProgramCounter.Should().Be(0);
        byte before = target.Machine.Processor.Registers.A;
        target.RunCycles(150);
        target.Machine.Processor.Registers.A.Should().NotBe(before);
    }

    /// <summary>
    ///  A program loads only into the RAM there is.
    /// </summary>
    [TestMethod]
    public void AProgramMustFitInTheRam()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject { ["ramKilobytes"] = 4 });
        target.Load(0x0FFF, [0x76]);
        target.Peek(0x0FFF).Should().Be(0x76);
        Action past = () => target.Load(0x0FFF, [0x00, 0x00]);
        past.Should().Throw<ArgumentException>().WithMessage("Program must fit in RAM; $1000 is not RAM.");
        target.Peek(0x0FFF).Should().Be(0x76, "nothing loads when part of it does not fit");
    }
}
