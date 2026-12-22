// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M740;

namespace Retrocore.Tests;

/// <summary>
///  The M50740 against its data sheet in Mitsubishi's <em>Single-Chip 8-Bit Microcomputers Data Book</em> (1984),
///  pages 3-3 to 3-14.
/// </summary>
[TestClass]
public class M50740Tests
{
    // A 3K ROM with code at $1400, where reset goes, and each interrupt's vector at $1n00 for the nth, 5 to 9, by
    // priority.
    private static M50740<M50740TestPins> Create(string code)
    {
        byte[] rom = new byte[M50740<M50740TestPins>.RomSize];
        rom.AsSpan().Fill(0xEA);
        Convert.FromHexString(code.Replace(" ", "")).CopyTo(rom, 0);
        rom[^2] = 0x00;
        rom[^1] = 0x14;
        for (int i = 0; i < 5; i++)
        {
            rom[^(4 + (2 * i))] = 0x00;
            rom[^(3 + (2 * i))] = (byte)(0x15 + i);
        }

        M50740<M50740TestPins> chip = new(rom, new M50740TestPins());
        chip.Processor.S = 0x62;
        Step(chip, 7);
        chip.Processor.ProgramCounter.Should().Be(0x1400);
        return chip;
    }

    private static void Step(M50740<M50740TestPins> chip, int cycles)
    {
        for (int i = 0; i < cycles; i++) { chip.StepCycle(); }
    }

    private static void RunInstructions(M50740<M50740TestPins> chip, int count)
    {
        for (int i = 0; i < count; i++)
        {
            do { chip.StepCycle(); } while (!chip.Processor.IsInstructionBoundary);
        }
    }

    /// <summary>
    ///  Only the two ROM sizes are taken.
    /// </summary>
    [TestMethod]
    public void TheRomHasItsSize()
    {
        Action small = () => _ = new M50740<M50740TestPins>(new byte[0x800], new M50740TestPins());
        small.Should().Throw<ArgumentException>();
        _ = new M50740<M50740TestPins>(new byte[M50740<M50740TestPins>.M50741RomSize], new M50740TestPins());
    }

    /// <summary>
    ///  Reset makes the ports inputs, sets timer X and its prescaler to <c>$01</c> and <c>$FF</c>, and clears the
    ///  control registers (Fig. 7).
    /// </summary>
    [TestMethod]
    public void ResetSetsTheRegisters()
    {
        const string Code = "3C FF E1  3C 55 E0  3C FF E3  3C FF E5  3C FF E9  3C FF FE  3C FF FF  3C 12 FD";
        M50740<M50740TestPins> chip = Create(Code);
        RunInstructions(chip, 8);
        chip.Pins.Driven[0].Should().Be((0x55, 0xFF));
        chip.Reset();
        chip.Pins.Driven[0].Should().Be((0x55, 0x00));
        chip.Pins.Driven.Select(port => port.Outputs).Should().Equal(0, 0, 0, 0);
        ushort[] registers = [0xE1, 0xE3, 0xE5, 0xE9, 0xFC, 0xFD, 0xFE, 0xFF];
        registers.Select(chip.Read).Should().Equal(0, 0, 0, 0, 0xFF, 0x01, 0, 0);
    }

    /// <summary>
    ///  A port reads its latch where its pins are outputs, whatever their level, and the pins elsewhere; a write
    ///  reaches the latch either way.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="address">Its data register, before its direction register.</param>
    [TestMethod]
    [DataRow(0, 0xE0)]
    [DataRow(1, 0xE2)]
    [DataRow(2, 0xE4)]
    [DataRow(3, 0xE8)]
    public void PortsReadLatchesAndPins(int port, int address)
    {
        M50740<M50740TestPins> chip = Create("EA");
        chip.Pins.Levels[port] = 0x3C;
        chip.Write((ushort)address, 0xA5);
        chip.Read((ushort)address).Should().Be(0x3C);
        chip.Write((ushort)(address + 1), 0xF0);
        chip.Pins.Driven[port].Should().Be((0xA5, 0xF0));
        chip.Read((ushort)address).Should().Be(0xAC);
        chip.Read((ushort)(address + 1)).Should().Be(0xF0);
    }

    /// <summary>
    ///  Timers 1 and 2 count sixteenths of the oscillator divided by their prescaler plus 2, and request an interrupt
    ///  each time round; timer X does from its own prescaler, and stops when told.
    /// </summary>
    [TestMethod]
    public void TimersCountTheirPrescalers()
    {
        // LDM #1 to the timer 1 and 2 prescaler and #2 to timer 1, #4 to timer 2, #0 to timer X's prescaler, #3 to it.
        M50740<M50740TestPins> chip = Create("3C 01 F9  3C 02 FA  3C 04 FB  3C 00 FC  3C 03 FD");
        RunInstructions(chip, 5);
        chip.Write(0xFE, 0x00);
        chip.Write(0xFF, 0x00);
        List<ulong> timer1 = [];
        List<ulong> timer2 = [];
        List<ulong> timerX = [];
        for (int i = 0; i < 400; i++)
        {
            chip.StepCycle();
            if ((chip.Read(0xFE) & 0x20) != 0) { timer1.Add(chip.Cycles); chip.Write(0xFE, 0x08); }
            if ((chip.Read(0xFE) & 0x08) != 0) { timer2.Add(chip.Cycles); chip.Write(0xFE, 0x20); }
            if ((chip.Read(0xFF) & 0x80) != 0) { timerX.Add(chip.Cycles); chip.Write(0xFF, 0x00); }
        }

        (timer1[1] - timer1[0]).Should().Be(4 * 3 * 3);
        (timer2[1] - timer2[0]).Should().Be(4 * 3 * 5);
        (timerX[1] - timerX[0]).Should().Be(4 * 2 * 4);

        // A latch of 0 divides by 1: a request at every one of the prescaler's.
        chip.Write(0xFA, 0x00);
        chip.Write(0xFE, 0x00);
        Step(chip, 4 * 3);
        chip.Read(0xFE).Should().Be(0x20);

        chip.Write(0xFF, 0x20);
        byte count = chip.Read(0xFD);
        Step(chip, 80);
        chip.Read(0xFD).Should().Be(count, "it would be two counts away by now");
    }

    /// <summary>
    ///  Timer X counts falls of the CNTR pin in its event counter mode, and the clock only while the pin is low in its
    ///  pulse width mode.
    /// </summary>
    [TestMethod]
    public void TimerXWatchesThePin()
    {
        M50740<M50740TestPins> chip = Create("EA");
        chip.Write(0xFF, 0x08);
        chip.Write(0xFC, 0x00);
        chip.Write(0xFD, 0x10);
        Step(chip, 64);
        chip.Read(0xFD).Should().Be(0x10);
        for (int i = 0; i < 4; i++)
        {
            chip.CounterPin = false;
            chip.CounterPin = true;
        }

        chip.Read(0xFD).Should().Be(0x0E);
        chip.Write(0xFF, 0x0C);
        Step(chip, 64);
        chip.Read(0xFD).Should().Be(0x0E);
        chip.CounterPin = false;
        Step(chip, 64);
        chip.Read(0xFD).Should().Be(0x06);
    }

    /// <summary>
    ///  Enabled interrupts are taken by priority, each clearing its request (Table 1): CNTR, timers X, 1 and 2, INT.
    ///  A program can clear a request but not make one.
    /// </summary>
    [TestMethod]
    public void InterruptsHavePriorities()
    {
        M50740<M50740TestPins> chip = Create("EA");
        chip.Write(0xFE, 0xFF);
        chip.Write(0xFF, 0xC0);
        chip.Read(0xFE).Should().Be(0x55, "a request can't be written");
        chip.Read(0xFF).Should().Be(0x40);

        // Every timer reaches 0 together, and both pins fall.
        foreach (ushort register in (ushort[])[0xF9, 0xFC]) { chip.Write(register, 0); }
        foreach (ushort register in (ushort[])[0xFA, 0xFB, 0xFD]) { chip.Write(register, 1); }
        chip.InterruptPin = false;
        chip.CounterPin = false;
        chip.Processor.Status = 0x04;
        Step(chip, 8);
        chip.Write(0xFF, 0xE0);
        chip.Write(0xFA, 0xFF);
        chip.Write(0xFB, 0xFF);
        chip.Read(0xFE).Should().Be(0xFF);

        ushort[] handlers = [0x1500, 0x1600, 0x1700, 0x1800, 0x1900];
        foreach (ushort handler in handlers)
        {
            while (!chip.Processor.IsInstructionBoundary) { chip.StepCycle(); }
            chip.Processor.Status = 0;
            RunInstructions(chip, 1);
            chip.Processor.ProgramCounter.Should().Be(handler);
        }

        chip.Read(0xFE).Should().Be(0x55);
        chip.InterruptPending.Should().BeFalse();

        chip.InterruptPin = true;
        chip.InterruptPin = false;
        chip.Read(0xFE).Should().Be(0x57);
        chip.Write(0xFE, 0x55);
        chip.Read(0xFE).Should().Be(0x55, "a program can clear a request");
    }

    /// <summary>
    ///  An access of the I/O expander's addresses takes one cycle more, and nothing there reads all ones.
    /// </summary>
    [TestMethod]
    public void TheExpanderTakesLonger()
    {
        M50740<M50740TestPins> chip = Create("A5 D0 E8 A5 40 E8");
        Step(chip, 3 + 1 + 1);
        chip.Processor.X.Should().Be(0);
        Step(chip, 1);
        chip.Processor.X.Should().Be(1);
        chip.Processor.A.Should().Be(0xFF);
        Step(chip, 3 + 2);
        chip.Processor.X.Should().Be(2);
    }

    /// <summary>
    ///  <c>STP</c> stops the oscillator until an interrupt, after which timer X counts from <c>$FF</c> and <c>$01</c>
    ///  before the processor goes on; timers 1 and 2 count too once the oscillator runs.
    /// </summary>
    [TestMethod]
    public void StopRestartsThroughTimerX()
    {
        M50740<M50740TestPins> chip = Create("3C 01 FE  3C 00 F9  3C FF FA  3C FF FB  58  42  E8");
        RunInstructions(chip, 5);
        Step(chip, 2);
        chip.Processor.IsStopped.Should().BeTrue();
        ulong stopped = chip.Cycles;
        stopped.Should().Be(chip.Processor.Cycles, "STP's last cycle counts");
        byte timer1 = chip.Read(0xFA);
        byte timer2 = chip.Read(0xFB);
        Step(chip, 1000);
        chip.Cycles.Should().Be(stopped);
        chip.Read(0xFA).Should().Be(timer1);
        chip.Read(0xFB).Should().Be(timer2);
        chip.InterruptPin = false;
        int waited = 0;
        while (chip.Processor.IsStopped)
        {
            chip.StepCycle();
            waited++;
        }

        waited.Should().BeInRange((4 * 257) - 3, 4 * 257);
        chip.Read(0xFA).Should().BeOneOf((byte)(timer1 - 128), (byte)(timer1 - 129));
        chip.Read(0xFB).Should().BeOneOf((byte)(timer2 - 128), (byte)(timer2 - 129));
        RunInstructions(chip, 1);
        chip.Processor.ProgramCounter.Should().Be(0x1900);
    }
}
