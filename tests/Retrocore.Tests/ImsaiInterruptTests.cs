// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Imsai;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI's PIC-8 interrupt and clock board and its RAM 4A boards' write protection, against their sections of the
///  user manual.
/// </summary>
[TestClass]
public class ImsaiInterruptTests
{
    private const int CyclesPerMillisecond = 2000;

    /// <summary>
    ///  The manual's test program for the RAM 4A (page 6-22): the switches go to the board's port, and the status read
    ///  back to the lights. Boards read only when they are selected, and once.
    /// </summary>
    [TestMethod]
    public void TheMemoryBoardsTestProgramShowsItsStatus()
    {
        ImsaiMachine machine = Machine(
            new() { MemoryProtection = true },
            [0xDB, 0xFF, 0xD3, 0xFE, 0xDB, 0xFE, 0xD3, 0xFF, 0xC3, 0x00, 0x00]);

        Lights(0x02 | 0x08).Should().Be(0xFF, "no board is selected for a read");
        Lights(0x03).Should().Be(0x0B, "board 0's third block is protected");
        Lights(0x01 | 0x08).Should().Be(0xFF);
        Lights(0x03).Should().Be(0x0F);
        Lights(0x53).Should().Be(0x5F, "the status gives the board's address");

        byte Lights(byte switches)
        {
            machine.FrontPanel.Switches = (ushort)(switches << 8);
            machine.Run(200);
            return machine.Bus.ProgrammedOutput;
        }
    }

    /// <summary>
    ///  A write to a protected block leaves the memory as it was and asks for an interrupt, whose board then answers each
    ///  read until the request is cleared. EXTERNAL CLEAR unprotects the block, and a debugger can write it.
    /// </summary>
    [TestMethod]
    public void AProtectedBlockTakesNoWrites()
    {
        ImsaiBus bus = new ImsaiMachine(new() { MemoryProtection = true, RamKilobytes = 16 }).Bus;
        ImsaiMemoryProtection boards = bus.Protection ?? throw new AssertFailedException("The RAM has no protection.");
        bus.Write(0x2800, 0x11);
        bus.Out(0xFEFE, 0x2A);
        bus.Write(0x2BFF, 0x22);
        bus.Write(0x2C00, 0x33);
        bus.Peek(0x2BFF).Should().Be(0);
        bus.Peek(0x2C00).Should().Be(0x33);
        boards.Interrupts.Should().BeTrue();
        bus.PeekPort(0xFE).Should().Be(0x2B);
        bus.In(0xFEFE).Should().Be(0x2B);
        bus.In(0xFEFE).Should().Be(0x2B, "the request keeps the board answering");
        bus.Out(0xFEFE, 0x10);
        boards.Interrupts.Should().BeTrue("another board's request is cleared");
        bus.Out(0xFEFE, 0x20);
        boards.Interrupts.Should().BeFalse();
        bus.In(0xFEFE).Should().Be(0xFF);

        bus.Poke(0x2800, 0x44);
        bus.Peek(0x2800).Should().Be(0x44);
        bus.Out(0xFEFE, 0x43);
        bus.In(0xFEFE).Should().Be(0xFF, "there is no RAM at $4000");
        bus.ExternalClear();
        bus.Write(0x2800, 0x55);
        bus.Peek(0x2800).Should().Be(0x55);
    }

    /// <summary>
    ///  Only a level above the current priority, which the port takes complemented, restarts the CPU, at 8 times the
    ///  level; with bit 3 at 0 any does. $09 leaves level 7 alone, as IMSAI's CP/M says it does.
    /// </summary>
    /// <param name="control">The byte the program writes to the PIC-8.</param>
    /// <param name="level">The memory boards' level.</param>
    /// <param name="interrupts">Whether it interrupts.</param>
    [TestMethod]
    [DataRow(0x09, 7, true)]
    [DataRow(0x09, 6, false)]
    [DataRow(0x0C, 3, false)]
    [DataRow(0x0C, 4, true)]
    [DataRow(0x0F, 0, false)]
    [DataRow(0x0F, 1, true)]
    [DataRow(0x00, 0, true)]
    [DataRow(0x01, 2, true)]
    public void OnlyAHigherLevelInterrupts(int control, int level, bool interrupts)
    {
        // Protect the block at $1000, write to it, and wait: each restart writes its level to the lights and stops.
        ImsaiMachine machine = Machine(
            new()
            {
                MemoryProtection = true,
                PriorityInterrupts = true,
                InterruptLevels = new() { MemoryProtection = level }
            },
            [
                0x31, 0x00, 0x08, 0x3E, (byte)control, 0xD3, 0xF7, 0x3E, 0x12, 0xD3, 0xFE,
                0xFB, 0x32, 0x00, 0x10, 0xC3, 0x0F, 0x01
            ],
            origin: 0x100);

        for (int restart = 0; restart < 8; restart++)
        {
            byte[] handler = [0x3E, (byte)(restart | 0x80), 0xD3, 0xFF, 0x76];
            Load(machine, restart * 8, handler);
        }

        machine.Run(1000);
        machine.Bus.ProgrammedOutput.Should().Be(interrupts ? (byte)(level | 0x80) : (byte)0);
        machine.Processor.IsWaiting.Should().Be(interrupts);
    }

    /// <summary>
    ///  The clock interrupts at each period of the rate the port starts while the CPU acknowledges it, and the 8214 gives
    ///  no other interrupt until the port is written.
    /// </summary>
    /// <param name="rate">The port's bit for the rate.</param>
    /// <param name="milliseconds">Its period.</param>
    [TestMethod]
    [DataRow(0x10, 1)]
    [DataRow(0x20, 10)]
    [DataRow(0x40, 100)]
    public void TheClockInterruptsAtItsRate(int rate, int milliseconds)
    {
        ImsaiMachine machine = Clock((byte)rate, writes: true);
        machine.Run((ulong)(10 * milliseconds * CyclesPerMillisecond));
        machine.Bus.Peek(0x2000).Should().BeInRange(9, 10);

        machine = Clock((byte)rate, writes: false);
        machine.Run((ulong)(10 * milliseconds * CyclesPerMillisecond));
        machine.Bus.Peek(0x2000).Should().Be(1, "the port was not written again");
    }

    /// <summary>
    ///  With interrupts off, the clock's request comes and goes with alternate periods.
    /// </summary>
    [TestMethod]
    public void AnUnansweredClockAsksEveryOtherPeriod()
    {
        ImsaiMachine machine = Machine(
            new() { PriorityInterrupts = true },
            [0xF3, 0x3E, 0x18, 0xD3, 0xF7, 0xC3, 0x05, 0x00]);

        ImsaiPic8 board = machine.Bus.Interrupts ?? throw new AssertFailedException("The machine has no PIC-8.");
        machine.Run(CyclesPerMillisecond / 4);
        List<bool> requests = [];
        for (int period = 0; period < 6; period++)
        {
            requests.Add(board.IntervalRequests);
            machine.Run(CyclesPerMillisecond);
        }

        bool first = requests[0];
        requests.Should().Equal(first, !first, first, !first, first, !first);
    }

    /// <summary>
    ///  Two rates at once interact as the manual's example has it: the faster interrupts for half of the slower's period.
    /// </summary>
    [TestMethod]
    public void TwoRatesInterruptHalfTheTime()
    {
        ImsaiMachine machine = Clock(0x50, writes: true);
        machine.Run(200 * CyclesPerMillisecond);
        ((int)machine.Bus.Peek(0x2000)).Should().BeInRange(98, 103);
    }

    /// <summary>
    ///  An acknowledge that the front panel holds keeps its restart on the bus, and the CPU takes it.
    /// </summary>
    [TestMethod]
    public void ASingleStepGoesThroughAnInterrupt()
    {
        ImsaiMachine machine = Clock(0x10, writes: true);
        machine.Run(100);
        machine.FrontPanel.Stop();
        machine.Run(100);
        int steps = 0;
        while ((machine.Processor.CycleStatus & 1) == 0 && steps++ < 1000)
        {
            machine.FrontPanel.SingleStep();
            machine.Run(CyclesPerMillisecond / 4);
        }

        machine.Processor.IsHeld.Should().BeTrue();
        machine.Lights.Data.Should().Be(0xF7, "level 6 is RST 6");
        int before = machine.Bus.Peek(0x2000);
        machine.FrontPanel.Run();
        machine.Run(200);
        ((int)machine.Bus.Peek(0x2000)).Should().Be(before + 1);
    }

    /// <summary>
    ///  The SIO 2's interrupts reach the CPU at their jumpers' levels.
    /// </summary>
    [TestMethod]
    public void TheSerialBoardInterrupts()
    {
        // The SIO 2's control port enables channel A's interrupts, whose transmitter is ready once enabled.
        ImsaiMachine machine = Machine(
            new() { PriorityInterrupts = true },
            [
                0x31, 0x00, 0x08, 0x3E, 0xCE, 0xD3, 0x03, 0x3E, 0x27, 0xD3, 0x03, 0x3E, 0x01, 0xD3, 0x08,
                0x3E, 0x0F, 0xD3, 0xF7, 0xFB, 0xC3, 0x14, 0x01
            ],
            origin: 0x100);

        machine.Bus.Poke(0x28, 0x76);
        machine.Run(1000);
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Processor.Registers.PC.Should().Be(0x29);
    }

    // Counts the clock's interrupts at $2000, and writes the PIC-8 after each or not.
    private static ImsaiMachine Clock(byte rate, bool writes)
    {
        byte control = (byte)(rate | 0x0F);
        ImsaiMachine machine = Machine(
            new() { PriorityInterrupts = true },
            [0x31, 0x00, 0x08, 0x3E, control, 0xD3, 0xF7, 0xFB, 0xC3, 0x08, 0x01],
            origin: 0x100);

        // Level 6 restarts at $30: INR M, by HL; MVI A; OUT; EI; RET.
        byte[] handler = [0xC3, 0x00, 0x02];
        byte[] body = [0x21, 0x00, 0x20, 0x34, 0x3E, control, 0xD3, writes ? (byte)0xF7 : (byte)0x7F, 0xFB, 0xC9];
        Load(machine, 0x30, handler);
        Load(machine, 0x200, body);
        return machine;
    }

    // A running machine with a program in memory.
    private static ImsaiMachine Machine(ImsaiConfiguration configuration, byte[] program, ushort origin = 0)
    {
        ImsaiMachine machine = new(configuration);
        Load(machine, origin, program);
        machine.Processor.Registers = machine.Processor.Registers with { PC = origin };
        machine.FrontPanel.Run();
        return machine;
    }

    private static void Load(ImsaiMachine machine, int address, byte[] bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            machine.Bus.Poke((ushort)(address + index), bytes[index]);
        }
    }
}
