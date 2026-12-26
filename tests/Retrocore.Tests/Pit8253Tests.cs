// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Intel 8253 and 8254 by their data sheets' mode definitions and timing diagrams.
/// </summary>
[TestClass]
public class Pit8253Tests
{
    /// <summary>
    ///  Quiet runs match individual clocks through wraps, output edges, gates and partially written or latched counts.
    /// </summary>
    /// <param name="is8254">Whether to test the 8254's counter and read-back behavior.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SharedClocksMatchIndividualClocks(bool is8254)
    {
        Pit8253 expected = new(is8254);
        Pit8253 actual = new(is8254);
        Random random = new(8253);
        Write(3, 0x30);
        Write(0, 0);
        Write(0, 0);
        Write(3, 0x74);
        Write(1, 18);
        Write(1, 0);
        Write(3, 0xB6);
        Write(2, 0);
        Write(2, 0);
        for (int clock = 0; clock < 250_000; clock++)
        {
            if (clock > 140_000 && random.Next(64) == 0)
            {
                int counter = random.Next(3);
                byte value = (byte)random.Next(256);
                switch (random.Next(7))
                {
                    case 0:
                        Write(3, value);
                        break;
                    case 1 or 2:
                        Write(counter, value);
                        break;
                    case 3:
                        bool level = (value & 1) != 0;
                        expected.SetGate(counter, level);
                        actual.SetGate(counter, level);
                        break;
                    case 4:
                        expected.Clock(counter);
                        actual.Clock(counter);
                        break;
                    case 5:
                        Write(3, (byte)(counter << 6));
                        break;
                    default:
                        actual.Read(counter).Should().Be(expected.Read(counter), $"counter {counter}, clock {clock}");
                        break;
                }
            }

            int before = Levels(expected);
            for (int counter = 0; counter < 3; counter++) { expected.Clock(counter); }
            bool sample = actual.Clock();
            int after = Levels(expected);
            if (after != Levels(actual) || (after != before && !sample))
            {
                Assert.Fail($"Output mismatch at clock {clock}");
            }

            if (clock % 197 == 17)
            {
                for (int counter = 0; counter < 3; counter++)
                {
                    actual.Peek(counter).Should().Be(expected.Peek(counter), $"counter {counter}, clock {clock}");
                    actual.Read(counter).Should().Be(expected.Read(counter), $"counter {counter}, clock {clock}");
                }
            }
        }

        void Write(int register, byte value)
        {
            expected.Write(register, value);
            actual.Write(register, value);
        }

        static int Levels(Pit8253 timer) => (timer.Output(0) ? 1 : 0) | (timer.Output(1) ? 2 : 0) | (timer.Output(2) ? 4 : 0);
    }

    // The output after each of a number of clocks of counter 0: H or L.
    private static string Outputs(Pit8253 timer, int clocks)
    {
        string levels = "";
        for (int clock = 0; clock < clocks; clock++)
        {
            timer.Clock(0);
            levels += timer.Output(0) ? 'H' : 'L';
        }

        return levels;
    }

    // The low byte of counter 0 after each of a number of clocks.
    private static string Counts(Pit8253 timer, int clocks)
    {
        List<string> counts = [];
        for (int clock = 0; clock < clocks; clock++)
        {
            timer.Clock(0);
            counts.Add($"{timer.Peek(0):X2}");
        }

        return string.Join(' ', counts);
    }

    /// <summary>
    ///  Each mode's output follows the data sheet's timing diagram, the same on both chips.
    /// </summary>
    /// <param name="control">The control word, for the low byte only.</param>
    /// <param name="count">The count.</param>
    /// <param name="trigger">Whether the gate rises after the count is written.</param>
    /// <param name="expected">The output after each clock.</param>
    [TestMethod]
    [DataRow(0x10, 4, false, "LLLLHHHH")]
    [DataRow(0x12, 3, true, "LLLHHHHH")]
    [DataRow(0x14, 3, false, "HHLHHLHH")]
    [DataRow(0x1C, 3, false, "HHLHHLHH")]
    [DataRow(0x16, 4, false, "HHLLHHLL")]
    [DataRow(0x16, 5, false, "HHHLLHHHLL")]
    [DataRow(0x1E, 3, false, "HHLHHLHH")]
    [DataRow(0x18, 3, false, "HHHLHHHH")]
    [DataRow(0x1A, 3, true, "HHHLHHHH")]
    public void ModesFollowTheirDiagrams(int control, int count, bool trigger, string expected)
    {
        foreach (bool is8254 in new[] { false, true })
        {
            Pit8253 timer = new(is8254);
            timer.SetGate(0, level: !trigger);
            timer.Write(3, (byte)control);
            timer.Output(0).Should().Be(control != 0x10, "the control word sets the output");
            timer.Write(0, (byte)count);
            if (trigger)
            {
                Outputs(timer, 3).Should().Be("HHH", "the counter waits for the gate");
                timer.SetGate(0, level: true);
            }

            Outputs(timer, expected.Length).Should().Be(expected, $"8254: {is8254}");
        }
    }

    /// <summary>
    ///  Mode 3 counts by two, and the chips take an odd count apart differently.
    /// </summary>
    /// <param name="is8254">Whether the timer is an 8254.</param>
    /// <param name="count">The count.</param>
    /// <param name="expected">The counter after each clock.</param>
    [TestMethod]
    [DataRow(false, 4, "04 02 04 02 04")]
    [DataRow(true, 4, "04 02 04 02 04")]
    [DataRow(false, 5, "05 04 02 05 02 05 04")]
    [DataRow(true, 5, "04 02 00 04 02 04 02")]
    public void SquareWaveCountsByTwo(bool is8254, int count, string expected)
    {
        Pit8253 timer = new(is8254);
        timer.Write(3, 0x16);
        timer.Write(0, (byte)count);
        Counts(timer, expected.Split(' ').Length).Should().Be(expected);
    }

    /// <summary>
    ///  The gate holds a mode 0 count, puts mode 2's output high and starts mode 2 over, and starts a mode 1 pulse again.
    /// </summary>
    [TestMethod]
    public void GateStopsAndTriggers()
    {
        Pit8253 timer = new();
        timer.SetGate(0, level: false);
        timer.Write(3, 0x10);
        timer.Write(0, 2);
        Counts(timer, 3).Should().Be("02 02 02", "the count loads with the gate low, and stands");
        timer.SetGate(0, level: true);
        Outputs(timer, 2).Should().Be("LH", "no clock is needed to load it");

        timer.Write(3, 0x14);
        timer.Write(0, 3);
        Outputs(timer, 3).Should().Be("HHL");
        timer.SetGate(0, level: false);
        timer.Output(0).Should().BeTrue("the gate raises the output without a clock");
        Outputs(timer, 3).Should().Be("HHH");
        timer.SetGate(0, level: true);
        Outputs(timer, 4).Should().Be("HHLH", "the count starts over");

        timer.SetGate(0, level: false);
        timer.Write(3, 0x12);
        timer.Write(0, 3);
        timer.SetGate(0, level: true);
        Outputs(timer, 2).Should().Be("LL");
        timer.SetGate(0, level: false);
        timer.SetGate(0, level: true);
        Outputs(timer, 4).Should().Be("LLLH");
    }

    /// <summary>
    ///  A new count waits for the end of mode 2's period, and restarts mode 0's and mode 4's.
    /// </summary>
    [TestMethod]
    public void NewCountsTakeEffectByMode()
    {
        Pit8253 timer = new();
        timer.Write(3, 0x14);
        timer.Write(0, 3);
        Counts(timer, 1).Should().Be("03");
        timer.Write(0, 5);
        Counts(timer, 4).Should().Be("02 01 05 04");

        timer.Write(3, 0x18);
        timer.Write(0, 5);
        Counts(timer, 2).Should().Be("05 04");
        timer.Write(0, 2);
        Outputs(timer, 4).Should().Be("HHLH");

        timer.Write(3, 0x10);
        timer.Write(0, 1);
        Outputs(timer, 2).Should().Be("LH");
        timer.Write(0, 1);
        timer.Output(0).Should().BeFalse();
        Outputs(timer, 2).Should().Be("LH");
    }

    /// <summary>
    ///  The first byte of a two-byte mode 0 count stops the counter, which on an 8254 lowers the output at once.
    /// </summary>
    /// <param name="is8254">Whether the timer is an 8254.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FirstByteStopsAnEventCount(bool is8254)
    {
        Pit8253 timer = new(is8254);
        timer.Write(3, 0x30);
        timer.Write(0, 1);
        timer.Write(0, 0);
        Outputs(timer, 2).Should().Be("LH");
        timer.Write(0, 2);
        timer.Output(0).Should().Be(!is8254);
        Counts(timer, 2).Should().Be("00 00");
        timer.Write(0, 0);
        timer.Output(0).Should().BeFalse();
        Outputs(timer, 3).Should().Be("LLH");
    }

    /// <summary>
    ///  A count of 0 is the longest, 65,536 or in decimal 10,000, and a decimal counter borrows by tens.
    /// </summary>
    [TestMethod]
    public void ZeroIsTheLongestCount()
    {
        foreach ((byte control, int length) in new (byte, int)[] { (0x34, 0x10000), (0x35, 10_000) })
        {
            Pit8253 timer = new();
            timer.Write(3, control);
            timer.Write(0, 0);
            timer.Write(0, 0);
            int clocks = 0;
            do
            {
                timer.Clock(0);
                clocks++;
            }
            while (timer.Output(0) && clocks < 100_000);

            clocks.Should().Be(length);
        }

        Pit8253 tens = new();
        tens.Write(3, 0x31);
        tens.Write(0, 0x00);
        tens.Write(0, 0x10);
        tens.Clock(0);
        tens.Clock(0);
        tens.Read(0).Should().Be(0x99);
        tens.Read(0).Should().Be(0x09);
    }

    /// <summary>
    ///  A latched count stays until it is read, low byte and then high, while the counter runs on.
    /// </summary>
    [TestMethod]
    public void LatchHoldsTheCount()
    {
        Pit8253 timer = new();
        timer.Write(3, 0xB4);
        timer.Write(2, 0x02);
        timer.Write(2, 0x01);
        timer.Clock(2);
        timer.Write(3, 0x80);
        timer.Clock(2);
        timer.Clock(2);
        timer.Clock(2);
        timer.Write(3, 0x80);
        timer.Read(2).Should().Be(0x02, "the second latch command does nothing");
        timer.Read(2).Should().Be(0x01);
        timer.Read(2).Should().Be(0xFF, "the count is $00FF by now");
        timer.Read(2).Should().Be(0x00);
        timer.Read(3).Should().Be(0xFF);
    }

    /// <summary>
    ///  The 8254's read-back command latches status and count of the counters it names, the status read first; the 8253
    ///  takes no notice of it.
    /// </summary>
    [TestMethod]
    public void ReadBackLatchesStatus()
    {
        Pit8253 timer = new(is8254: true);
        timer.Write(3, 0x54);
        timer.Write(1, 7);
        timer.Write(3, 0xC4);
        timer.Clock(1);
        timer.Clock(1);
        timer.Read(1).Should().Be(0xD4, "the output is high and the count has not loaded");
        timer.Read(1).Should().Be(0x00);
        timer.Read(1).Should().Be(6);
        timer.Write(3, 0xE4);
        timer.Read(1).Should().Be(0x94);
        timer.Read(1).Should().Be(6);

        Pit8253 older = new();
        older.Write(3, 0x54);
        older.Write(1, 7);
        older.Clock(1);
        older.Write(3, 0xE4);
        older.Read(1).Should().Be(7);
    }

    /// <summary>
    ///  The 8254's status shows a count that has not loaded, also while the next one is half written.
    /// </summary>
    [TestMethod]
    public void HalfWrittenCountHasNotLoaded()
    {
        Pit8253 timer = new(is8254: true);
        timer.Write(3, 0x30);
        timer.Write(0, 5);
        timer.Write(0, 0);
        timer.Write(0, 6);
        timer.Clock(0);
        timer.Write(3, 0xE2);
        timer.Read(0).Should().Be(0x70);
        timer.Write(0, 0);
        timer.Clock(0);
        timer.Write(3, 0xE2);
        timer.Read(0).Should().Be(0x30);
        timer.Read(0).Should().Be(6);
    }
}
