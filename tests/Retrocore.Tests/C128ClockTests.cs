// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 8502's 1 and 2 MHz clocks against the guide's chapter 16 ("2 MHz operation", "System clock control" and
///  "Clock stretching"), on a kernal ROM made for the test, so no dumps are needed.
/// </summary>
[TestClass]
public class C128ClockTests
{
    // NOP, NOP, JMP $E000: no I/O.
    private static readonly byte[] s_noIo = [0xEA, 0xEA, 0x4C, 0x00, 0xE0];

    // LDA $D012, JMP $E000: a read of the VIC-IIe each pass.
    private static readonly byte[] s_vicRead = [0xAD, 0x12, 0xD0, 0x4C, 0x00, 0xE0];

    // LDA $D800, JMP $E000: a read of the colour RAM each pass.
    private static readonly byte[] s_colourRead = [0xAD, 0x00, 0xD8, 0x4C, 0x00, 0xE0];

    // LDA $D600, JMP $E000: a read of the VDC's status each pass.
    private static readonly byte[] s_vdcRead = [0xAD, 0x00, 0xD6, 0x4C, 0x00, 0xE0];

    /// <summary>
    ///  At 1 MHz the 8502 runs one cycle a step.
    /// </summary>
    [TestMethod]
    public void OneMegahertzRunsACycleAStep()
    {
        C128Machine machine = Started(s_noIo);
        int steps = machine.Vic.CyclesPerFrame;
        Assert.AreEqual((ulong)steps, Run(machine, steps));
    }

    /// <summary>
    ///  At 2 MHz the 8502 runs two cycles a step but one in each of the VIC-IIe's five refresh cycles a line.
    /// </summary>
    [TestMethod]
    public void TwoMegahertzRunsTwoCyclesAStepButInRefresh()
    {
        C128Machine machine = Started(s_noIo);
        SetClock(machine, 1);
        int lines = machine.Vic.LinesPerFrame;
        int steps = machine.Vic.CyclesPerLine * lines;
        Assert.AreEqual((ulong)((2 * steps) - (5 * lines)), Run(machine, steps));
    }

    /// <summary>
    ///  At 2 MHz the VIC-IIe never takes the bus, so its bad lines, which hold BA low at 1 MHz, don't hold it low.
    /// </summary>
    [TestMethod]
    public void TwoMegahertzHasNoBadLines()
    {
        C128Machine machine = Started(s_noIo);
        machine.Bus.WriteIo(0x011, 0x1B);
        int lines = machine.Vic.LinesPerFrame;
        int steps = machine.Vic.CyclesPerLine * lines;

        // DEN enables the bad lines from line $30 of this frame.
        Run(machine, steps);
        Assert.IsTrue(BusUnavailableSteps(machine, steps) > 0, "Bad lines hold BA low at 1 MHz.");

        SetClock(machine, 1);
        Assert.AreEqual(1, machine.Bus.ReadIo(0x030) & 1);
        Assert.AreEqual((ulong)((2 * steps) - (5 * lines)), Run(machine, steps));
        Assert.AreEqual(0, BusUnavailableSteps(machine, steps));
    }

    /// <summary>
    ///  A read of the VIC-IIe in a step's first half is stretched to the end of the cycle, so a loop reading it runs
    ///  slower than one that doesn't but faster than at 1 MHz; the colour RAM and the VDC aren't stretched.
    /// </summary>
    /// <param name="loop">The loop.</param>
    /// <param name="stretches">Whether its read is stretched.</param>
    [TestMethod]
    [DataRow(nameof(s_vicRead), true)]
    [DataRow(nameof(s_colourRead), false)]
    [DataRow(nameof(s_vdcRead), false)]
    public void ClockedIoStretchesTheCycle(string loop, bool stretches)
    {
        byte[] code = loop switch
        {
            nameof(s_vicRead) => s_vicRead,
            nameof(s_colourRead) => s_colourRead,
            nameof(s_vdcRead) => s_vdcRead,
            _ => throw new ArgumentOutOfRangeException(nameof(loop))
        };

        C128Machine machine = Started(code);
        SetClock(machine, 1);
        int lines = machine.Vic.LinesPerFrame;
        int steps = machine.Vic.CyclesPerLine * lines;
        ulong unstretched = (ulong)((2 * steps) - (5 * lines));
        ulong cycles = Run(machine, steps);
        if (stretches)
        {
            Assert.IsTrue(cycles > (ulong)steps && cycles < unstretched, $"{cycles} cycles in {steps} steps.");
        }
        else
        {
            Assert.AreEqual(unstretched, cycles);
        }
    }

    /// <summary>
    ///  Clearing CLKRATE's bit 0 brings back 1 MHz and gives the VIC-IIe the bus again.
    /// </summary>
    [TestMethod]
    public void ClearingTheBitBringsBackOneMegahertz()
    {
        C128Machine machine = Started(s_noIo);
        machine.Bus.WriteIo(0x011, 0x1B);
        SetClock(machine, 1);
        int steps = machine.Vic.CyclesPerFrame;
        Assert.AreEqual(0, BusUnavailableSteps(machine, steps));

        SetClock(machine, 0);
        Assert.IsFalse(machine.Bus.FastClock);
        Assert.AreEqual((ulong)steps, Run(machine, steps));
        Assert.IsTrue(BusUnavailableSteps(machine, steps) > 0);
    }

    /// <summary>
    ///  A write to CLKRATE takes one more cycle at the old speed, either way.
    /// </summary>
    [TestMethod]
    public void TheClockChangesACycleAfterTheWrite()
    {
        C128Machine machine = Started(s_noIo);
        while (machine.Vic.Cycle != 20)
        {
            machine.Step();
        }

        machine.Bus.WriteIo(0x030, 1);
        Assert.AreEqual(1UL, Run(machine, 1));
        Assert.AreEqual(2UL, Run(machine, 1));
        machine.Bus.WriteIo(0x030, 0);
        Assert.AreEqual(2UL, Run(machine, 1));
        Assert.AreEqual(1UL, Run(machine, 1));
    }

    /// <summary>
    ///  At 2 MHz the picture is what the 8502 has on the bus: a column's dots are the byte in the first half of its
    ///  g-access's cycle, and its colour on a bad line the low four bits of the byte in the second half of the cycle
    ///  before, or of the cycle's only one.
    /// </summary>
    [TestMethod]
    public void TwoMegahertzDrawsTheProcessorsBytes()
    {
        // Two-cycle opcodes with operands that differ, so each half's bytes do.
        byte[] code = new byte[64];
        for (int index = 0; index < 60; index += 2)
        {
            code[index] = 0xC9;
            code[index + 1] = (byte)((index * 37) + 0x53);
        }

        code[60] = 0x4C;
        code[62] = 0xE0;
        C128Machine machine = Started(code);
        machine.Bus.WriteIo(0x011, 0x1B);
        machine.Bus.WriteIo(0x016, 0x08);
        machine.Bus.WriteIo(0x020, 0);
        machine.Bus.WriteIo(0x021, 6);
        SetClock(machine, 1);
        Run(machine, machine.Vic.CyclesPerFrame);
        while (machine.Vic.Line != 51 || machine.Vic.Cycle != 1)
        {
            machine.Step();
        }

        byte[] first = new byte[66];
        byte[] second = new byte[66];
        int cycles = 0;
        machine.ProcessorCycled = () =>
        {
            int cycle = machine.Vic.Cycle;
            byte value = (byte)machine.Processor.LastCycle.Value;
            if (cycles++ == 0)
            {
                first[cycle] = value;
            }

            second[cycle] = value;
        };

        while (machine.Vic.Line == 51)
        {
            cycles = 0;
            machine.Step();
        }

        machine.ProcessorCycled = null;
        int row = 51 - 41;
        for (int column = 0; column < 40; column++)
        {
            for (int dot = 0; dot < 8; dot++)
            {
                int expected = (first[16 + column] & (0x80 >> dot)) != 0 ? second[15 + column] & 15 : 6;
                machine.Vic.ScannedColour(32 + (8 * column) + dot, row).Should().Be(expected, $"column {column}, dot {dot}");
            }
        }
    }

    /// <summary>
    ///  A bad line's character at 2 MHz is the byte the 8502 reads from CLKRATE or the keyboard's lines in the c-access's
    ///  cycle, as from any of the VIC-IIe's registers.
    /// </summary>
    /// <param name="register">The register's low byte.</param>
    [TestMethod]
    [DataRow(0x2F)]
    [DataRow(0x30)]
    public void TwoMegahertzCharactersAreRegistersRead(int register)
    {
        // XSCAN low, so that it reads as $F8, and CLKRATE reads as $FD. Only that character has dots.
        byte value = (byte)(register == 0x2F ? 0xF8 : 0xFD);
        C128Machine machine = Started([0xAD, (byte)register, 0xD0, 0x4C, 0x00, 0xE0]);
        machine.Bus.Ram.Slice(0x1000 + (value * 8), 8).Fill(0xFF);
        machine.Bus.WriteIo(0x02F, 0);
        machine.Bus.WriteIo(0x011, 0x1B);
        machine.Bus.WriteIo(0x016, 0x08);
        machine.Bus.WriteIo(0x018, 0x14);
        machine.Bus.WriteIo(0x020, 6);
        machine.Bus.WriteIo(0x021, 6);
        SetClock(machine, 1);
        Run(machine, machine.Vic.CyclesPerFrame);
        while (machine.Vic.Line != 51 || machine.Vic.Cycle != 1)
        {
            machine.Step();
        }

        bool[] read = new bool[66];
        machine.ProcessorCycled = () =>
        {
            read[machine.Vic.Cycle] |= machine.Processor.LastCycle.Address == 0xD000 + register;
        };

        while (machine.Vic.Line == 51)
        {
            machine.Step();
        }

        // The next line is drawn at 1 MHz, from the characters that the bad line's c-accesses read.
        machine.ProcessorCycled = null;
        machine.Bus.WriteIo(0x030, 0);
        while (machine.Vic.Line != 53)
        {
            machine.Step();
        }

        read.AsSpan(15, 40).Contains(value: true).Should().BeTrue();
        for (int column = 0; column < 40; column++)
        {
            bool drawn = machine.Vic.ScannedColour(32 + (8 * column), 52 - 41) != 6;
            drawn.Should().Be(read[15 + column], $"column {column}");
        }
    }

    // Writes CLKRATE and runs the cycle before the new speed.
    private static void SetClock(C128Machine machine, byte value)
    {
        machine.Bus.WriteIo(0x030, value);
        machine.Step();
    }

    // A machine whose kernal ROM holds the loop at $E000 and points the reset vector at it, with the 8502 given the
    // bus as the Z80's start-up would (MCR $B1) and through its reset sequence.
    private static C128Machine Started(byte[] loop)
    {
        byte[] kernal = new byte[0x4000];
        loop.CopyTo(kernal, 0x2000);
        kernal[0x3FFC] = 0x00;
        kernal[0x3FFD] = 0xE0;
        C128Machine machine = new(new C128Roms(new byte[0x4000], new byte[0x4000], kernal, new byte[0x2000]));
        machine.Bus.WriteIo(0x505, 0xB1);
        Assert.IsTrue(machine.RunUntil(static m => m.Processor.Registers.ProgramCounter >= 0xE000, 100));
        return machine;
    }

    // Runs steps and returns how many of them the VIC-IIe held BA low in.
    private static int BusUnavailableSteps(C128Machine machine, int steps)
    {
        int count = 0;
        for (int step = 0; step < steps; step++)
        {
            machine.Step();
            if (machine.Vic.BusUnavailable)
            {
                count++;
            }
        }

        return count;
    }

    // Runs steps and returns the 8502's cycles in them, counting the ones a low RDY holds.
    private static ulong Run(C128Machine machine, int steps)
    {
        ulong start = machine.Processor.CycleCount;
        for (int step = 0; step < steps; step++)
        {
            machine.Step();
        }

        return machine.Processor.CycleCount - start;
    }
}
