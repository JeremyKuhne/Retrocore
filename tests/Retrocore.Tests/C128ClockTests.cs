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
        machine.Bus.WriteIo(0x030, 1);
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

        machine.Bus.WriteIo(0x030, 1);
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
        machine.Bus.WriteIo(0x030, 1);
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
        machine.Bus.WriteIo(0x030, 1);
        int steps = machine.Vic.CyclesPerFrame;
        Assert.AreEqual(0, BusUnavailableSteps(machine, steps));

        machine.Bus.WriteIo(0x030, 0);
        Assert.IsFalse(machine.Bus.FastClock);
        Assert.AreEqual((ulong)steps, Run(machine, steps));
        Assert.IsTrue(BusUnavailableSteps(machine, steps) > 0);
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
