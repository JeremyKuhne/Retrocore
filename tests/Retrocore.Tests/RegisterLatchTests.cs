// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Cpu.M6809;
using Retrocore.Cpu.Z80;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  Each core's public registers hold only what instructions name; the internal latches are apart, and a public
///  edit the processor can't hold is refused.
/// </summary>
[TestClass]
public class RegisterLatchTests
{
    /// <summary>
    ///  The Z80 takes interrupt modes 0 to 2 and refuses 3, keeping what it had.
    /// </summary>
    [TestMethod]
    public void Z80RefusesAnInterruptModeItHasNot()
    {
        Z80Processor<Z80TestBus> cpu = new(new Z80TestBus());
        cpu.Registers = cpu.Registers with { InterruptMode = 2 };
        Action invalid = () => cpu.Registers = cpu.Registers with { InterruptMode = 3 };

        invalid.Should().Throw<ArgumentOutOfRangeException>();
        cpu.Registers.InterruptMode.Should().Be(2);
    }

    /// <summary>
    ///  The Z80's latches are set apart from its registers, and setting the registers leaves them.
    /// </summary>
    [TestMethod]
    public void Z80LatchesStandApartFromItsRegisters()
    {
        Z80Processor<Z80TestBus> cpu = new(new Z80TestBus());
        Z80Latches latches = new()
        {
            WZ = 0x1234,
            Q = 0x28,
            AfterEnable = true,
            AfterLoadInterrupt = true
        };

        cpu.Latches = latches;
        cpu.Registers = cpu.Registers with { A = 0x55 };

        cpu.Latches.Should().Be(latches);
        cpu.Reset();
        Z80Latches cleared = default;
        cpu.Latches.Should().Be(cleared);
    }

    /// <summary>
    ///  The 8085 takes three interrupt masks; the 8080 has no masks and no SOD.
    /// </summary>
    [TestMethod]
    public void I8080RefusesMasksItHasNot()
    {
        I8080Processor<Z80TestBus> i8085 = new(new Z80TestBus(), I8080Variant.I8085);
        i8085.Registers = i8085.Registers with { InterruptMask = 7, SerialOutput = true };
        Action tooMany = () => i8085.Registers = i8085.Registers with { InterruptMask = 8 };
        tooMany.Should().Throw<ArgumentOutOfRangeException>();

        I8080Processor<Z80TestBus> i8080 = new(new Z80TestBus(), I8080Variant.I8080);
        Action mask = () => i8080.Registers = i8080.Registers with { InterruptMask = 1 };
        Action serial = () => i8080.Registers = i8080.Registers with { SerialOutput = true };
        mask.Should().Throw<ArgumentOutOfRangeException>();
        serial.Should().Throw<ArgumentOutOfRangeException>();

        i8080.Latches = new() { AfterEnable = true };
        i8080.Latches.AfterEnable.Should().BeTrue();
    }

    /// <summary>
    ///  Setting the 6809's registers doesn't arm NMI; its latch does, and so does loading S through the debug view.
    /// </summary>
    [TestMethod]
    public void M6809ArmsNmiOnlyByItsLatchOrALoadOfS()
    {
        M6809Processor<RamBus> cpu = new(new RamBus(new byte[0x10000]));
        cpu.Reset();
        cpu.StepInstruction();
        cpu.Registers = cpu.Registers with { S = 0x1000 };
        cpu.Latches.NmiArmed.Should().BeFalse();

        cpu.Latches = new() { NmiArmed = true };
        cpu.Latches.NmiArmed.Should().BeTrue();

        cpu.Reset();
        cpu.StepInstruction();
        ((ICpuDebugView)cpu).TrySetRegister("S", 0x2000).Should().BeTrue();
        cpu.Latches.NmiArmed.Should().BeTrue();
    }
}
