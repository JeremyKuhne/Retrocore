// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The Mega ST's blitter and clock, on its board: Atari's manual of 1987 gives what each register does and the program
///  the copies' settings are from.
/// </summary>
[TestClass]
public sealed class StBlitterTests
{
    private const uint Chip = 0xFF_8A00;
    private const uint SourceXIncrement = Chip + 0x20;
    private const uint SourceYIncrement = Chip + 0x22;
    private const uint SourceAddress = Chip + 0x24;
    private const uint EndMask1 = Chip + 0x28;
    private const uint DestinationXIncrement = Chip + 0x2E;
    private const uint DestinationYIncrement = Chip + 0x30;
    private const uint DestinationAddress = Chip + 0x32;
    private const uint XCount = Chip + 0x36;
    private const uint YCount = Chip + 0x38;
    private const uint HalftoneOperation = Chip + 0x3A;
    private const uint LogicOperation = Chip + 0x3B;
    private const uint Control = Chip + 0x3C;
    private const uint Skew = Chip + 0x3D;

    private const int Busy = 0x80;
    private const int Hog = 0x40;
    private const int Smudge = 0x20;
    private const int ExtraRead = 0x80;
    private const int NoFinalRead = 0x40;

    private const uint Source = 0x1_0000;
    private const uint Destination = 0x2_0000;
    private const int LineBytes = 12;
    private const int Lines = 4;
    private const int LineDots = LineBytes * 8;

    // The clocks from the BUSY bit's write, at a slot's start, to the blitter's first cycle.
    private const ulong Start = 8;

    /// <summary>
    ///  The registers read back what they have, and the bits no register has as 0.
    /// </summary>
    [TestMethod]
    public void RegistersReadBack()
    {
        StBus bus = StBoard.CreateMega();
        for (uint i = 0; i < 0x3A; i += 2) { bus.WriteWord(Chip + i, 0xFFFF); }
        bus.WriteWord(HalftoneOperation, 0xFFFF);
        bus.WriteWord(Control, 0x7FFF);

        bus.ReadWord(Chip).Should().Be(0xFFFF);
        bus.ReadWord(Chip + 0x1E).Should().Be(0xFFFF);
        bus.ReadWord(SourceXIncrement).Should().Be(0xFFFE);
        bus.ReadWord(SourceYIncrement).Should().Be(0xFFFE);
        bus.ReadWord(SourceAddress).Should().Be(0x00FF);
        bus.ReadWord(SourceAddress + 2).Should().Be(0xFFFE);
        bus.ReadWord(EndMask1 + 4).Should().Be(0xFFFF);
        bus.ReadWord(DestinationXIncrement).Should().Be(0xFFFE);
        bus.ReadWord(DestinationYIncrement).Should().Be(0xFFFE);
        bus.ReadWord(DestinationAddress).Should().Be(0x00FF);
        bus.ReadWord(DestinationAddress + 2).Should().Be(0xFFFE);
        bus.ReadWord(XCount).Should().Be(0xFFFF);
        bus.ReadWord(YCount).Should().Be(0xFFFF);
        bus.ReadWord(HalftoneOperation).Should().Be(0x030F);
        bus.ReadWord(Control).Should().Be(0x6FCF);
        bus.ReadWord(Chip + 0x3E).Should().Be(0);
        bus.Peek(Skew).Should().Be(0xCF);
    }

    /// <summary>
    ///  A byte written to a word register changes nothing.
    /// </summary>
    [TestMethod]
    public void BytesDoNotReachWordRegisters()
    {
        StBus bus = StBoard.CreateMega();
        bus.WriteWord(XCount, 0x1234);
        bus.WriteByte(XCount, 0x56);
        bus.WriteByte(XCount + 1, 0x78);
        bus.ReadWord(XCount).Should().Be(0x1234);
    }

    /// <summary>
    ///  An ST has nothing at the blitter's addresses, and the 6850s' block has nothing at the clock's.
    /// </summary>
    [TestMethod]
    public void OnlyTheMegaHasThem()
    {
        StBus st = StBoard.Create();
        st.Area(Chip).Should().Be(StMemoryArea.None);
        st.Area(0xFF_FC21).Should().Be(StMemoryArea.Acia);
        StBus mega = StBoard.CreateMega();
        mega.Area(Chip).Should().Be(StMemoryArea.Blitter);
        mega.Area(Chip + 0x3F).Should().Be(StMemoryArea.Blitter);
        mega.Area(Chip + 0x40).Should().Be(StMemoryArea.None);
        mega.Area(0xFF_FC1F).Should().Be(StMemoryArea.Acia);
        mega.Area(0xFF_FC20).Should().Be(StMemoryArea.Clock);
        mega.Area(0xFF_FC3F).Should().Be(StMemoryArea.Clock);
        mega.Area(0xFF_FC40).Should().Be(StMemoryArea.Acia);
        mega.Read(Chip, new(M68000FunctionCode.UserData, M68000DataStrobes.Word), out _).Ending
            .Should().Be(BusEnding.BusError);
    }

    /// <summary>
    ///  A fill writes a word a bus cycle, never reading, and leaves the counts and the address where it ended.
    /// </summary>
    [TestMethod]
    public void AFillOnlyWrites()
    {
        StBus bus = StBoard.CreateMega();
        Prepare(bus, words: 3, lines: 2, halftone: 0, logic: 0xF);
        bus.WriteWord(DestinationYIncrement, 6);
        bus.WriteByte(Control, Busy);
        bus.RunTo(Start + (5 * 4) - 1);
        bus.ReadWord(YCount).Should().Be(1);
        bus.ReadWord(XCount).Should().Be(1);
        bus.ReadWord(Control).Should().Be(0x8100, "the line number counts lines");
        (bus.Mfp.Inputs & 8).Should().Be(8);

        bus.RunTo(Start + (5 * 4));
        bus.ReadWord(YCount).Should().Be(0);
        bus.ReadWord(XCount).Should().Be(3);
        bus.ReadWord(Control).Should().Be(0x0200);
        (bus.Mfp.Inputs & 8).Should().Be(0);
        Words(bus, Destination, 9).Should().Equal(0xFFFF, 0xFFFF, 0xFFFF, 0, 0, 0xFFFF, 0xFFFF, 0xFFFF, 0);
        bus.ReadWord(DestinationAddress + 2).Should().Be(4 + 6 + 4 + 6);
    }

    /// <summary>
    ///  Setting BUSY with a finished transfer's count of lines starts nothing.
    /// </summary>
    [TestMethod]
    public void AFinishedTransferDoesNotStart()
    {
        StBus bus = StBoard.CreateMega();
        bus.WriteByte(Control, Busy | 5);
        bus.ReadWord(Control).Should().Be(0x0500);
    }

    /// <summary>
    ///  A HOG transfer of 32 cycles keeps the 68000 from the bus for those and the slots of arbitration at each end.
    /// </summary>
    /// <param name="id">The board's model.</param>
    /// <param name="arbitration">The slots of arbitration, 1 at each end and 1 more at the Mega STE's start.</param>
    [TestMethod]
    [DataRow("megast", 0)]
    [DataRow("atariste", 2)]
    [DataRow("megaste", 3)]
    public void HogTransferIncludesArbitration(string id, int arbitration)
    {
        StModel model = StModel.All.Single(m => m.Id == id);
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        bus.WriteByte(0xFF_8001, model.RamSize == 0x20_0000 ? 0xA : 5);
        Prepare(bus, words: 16, lines: 1, halftone: 2, logic: 3);
        bus.RunToBeam(63, 68);
        ulong start = bus.Glue.LineStart + 64;
        bus.WriteByte(Control, Busy | Hog);
        bus.RunTo(start + 400);
        bus.BusHeldUntil.Should().Be(start + 8 + (4 * (32 + (ulong)arbitration)));
    }

    /// <summary>
    ///  Each logic operation is the manual's rule, and reads only what the rule uses.
    /// </summary>
    /// <param name="operation">The operation.</param>
    /// <param name="result">What it makes of a source of <c>$FF00</c> and a destination of <c>$F0F0</c>.</param>
    /// <param name="cycles">The bus cycles a word takes.</param>
    [TestMethod]
    [DataRow(0x0, 0x0000, 1)]
    [DataRow(0x1, 0xF000, 3)]
    [DataRow(0x2, 0x0F00, 3)]
    [DataRow(0x3, 0xFF00, 2)]
    [DataRow(0x4, 0x00F0, 3)]
    [DataRow(0x5, 0xF0F0, 2)]
    [DataRow(0x6, 0x0FF0, 3)]
    [DataRow(0x7, 0xFFF0, 3)]
    [DataRow(0x8, 0x000F, 3)]
    [DataRow(0x9, 0xF00F, 3)]
    [DataRow(0xA, 0x0F0F, 2)]
    [DataRow(0xB, 0xFF0F, 3)]
    [DataRow(0xC, 0x00FF, 2)]
    [DataRow(0xD, 0xF0FF, 3)]
    [DataRow(0xE, 0x0FFF, 3)]
    [DataRow(0xF, 0xFFFF, 1)]
    public void LogicOperations(int operation, int result, int cycles)
    {
        StBus bus = StBoard.CreateMega();
        bus.WriteWord(Source, 0xFF00);
        bus.WriteWord(Destination, 0xF0F0);
        Prepare(bus, words: 1, lines: 1, halftone: 2, operation);
        bus.WriteByte(Control, Busy);
        CyclesToEnd(bus).Should().Be(cycles);
        bus.ReadWord(Destination).Should().Be(result);
    }

    /// <summary>
    ///  Each halftone operation, the pattern's word by the line number, which wraps, or by the source with smudge.
    /// </summary>
    /// <param name="operation">The operation.</param>
    /// <param name="control">The first line's number, with smudge or without.</param>
    /// <param name="yIncrement">The destination's Y increment, whose sign says which way the lines count.</param>
    /// <param name="first">The first line's word.</param>
    /// <param name="second">The second's.</param>
    [TestMethod]
    [DataRow(0, 15, 2, 0xFFFF, 0xFFFF)]
    [DataRow(1, 15, 2, 0x8F0F, 0x8000)]
    [DataRow(1, 0, -2, 0x8000, 0x8F0F)]
    [DataRow(2, 0, 2, 0x1234, 0x5673)]
    [DataRow(3, 2, 2, 0x1234 & 0x8202, 0x5673 & 0x8303)]
    [DataRow(1, Smudge, 2, 0x8404, 0x8303)]
    [DataRow(3, Smudge, 2, 0x1234 & 0x8404, 0x5673 & 0x8303)]
    public void Halftones(int operation, int control, int yIncrement, int first, int second)
    {
        StBus bus = StBoard.CreateMega();
        for (int i = 0; i < 16; i++) { bus.WriteWord(Chip + ((uint)i * 2), (i * 0x101) ^ 0x8000); }
        bus.WriteWord(Source, 0x1234);
        bus.WriteWord(Source + 2, 0x5673);
        Prepare(bus, words: 1, lines: 2, operation, logic: 3);
        bus.WriteWord(SourceYIncrement, 2);
        bus.WriteWord(DestinationYIncrement, yIncrement & 0xFFFF);
        bus.WriteByte(Control, Busy | control);
        CyclesToEnd(bus);
        bus.ReadWord(Destination).Should().Be(first);
        bus.ReadWord((uint)(Destination + yIncrement)).Should().Be(second);
    }

    /// <summary>
    ///  Copies of rectangles of dots, from every place in a word to every other, are the same as copies made a dot at a
    ///  time. From left to right the settings are those of the manual's program, and from the lower right to the upper
    ///  left, whose source words enter the buffer from the other side, those of TOS 1.04, which is also where a copy
    ///  within one word has its source's X increment negative to shift left. The manual's program doesn't do that, and
    ///  its settings can't shift such a word left.
    /// </summary>
    /// <param name="width">The rectangle's width.</param>
    /// <param name="reversed">Whether to copy from the lower right.</param>
    [TestMethod]
    [DataRow(1, false)]
    [DataRow(5, false)]
    [DataRow(16, false)]
    [DataRow(17, false)]
    [DataRow(33, false)]
    [DataRow(48, false)]
    [DataRow(1, true)]
    [DataRow(5, true)]
    [DataRow(16, true)]
    [DataRow(17, true)]
    [DataRow(33, true)]
    [DataRow(48, true)]
    public void CopiesDots(int width, bool reversed)
    {
        // By bit 0 for a shift left, and bit 1 for equal spans of source and destination words.
        int[] flags = reversed
            ? [NoFinalRead, ExtraRead, NoFinalRead | ExtraRead, 0]
            : [NoFinalRead, ExtraRead, 0, NoFinalRead | ExtraRead];

        for (int from = 0; from < 16; from++)
        {
            for (int to = 0; to < 16; to++)
            {
                StBus bus = StBoard.CreateMega();
                bool[,] expected = Fill(bus, from, to, width);
                int sourceSpan = (from + width - 1) / 16;
                int span = (to + width - 1) / 16;
                int left = 0xFFFF >> to;
                int right = 0xFFFF & ~(0x7FFF >> ((to + width - 1) & 15));
                if (span == 0) { left = right = left & right; }
                int index = (from > to ? 1 : 0) | (span == sourceSpan ? 2 : 0);
                bool isWord = span == 0 && sourceSpan == 0;
                int direction = reversed ? -1 : 1;
                int line = LineBytes * (Lines - 1);

                Prepare(bus, span + 1, Lines, halftone: 2, logic: 3);
                bus.WriteWord(EndMask1, reversed ? right : left);
                bus.WriteWord(EndMask1 + 4, reversed ? left : right);
                bus.WriteWord(SourceAddress + 2, reversed ? line + (sourceSpan * 2) : 0);
                bus.WriteWord(DestinationAddress + 2, reversed ? line + (span * 2) : 0);
                bus.WriteWord(SourceXIncrement, (isWord ? to - from : direction * 2) & 0xFFFF);
                bus.WriteWord(DestinationXIncrement, (direction * 2) & 0xFFFF);
                bus.WriteWord(SourceYIncrement, (direction * (LineBytes - (sourceSpan * 2))) & 0xFFFF);
                bus.WriteWord(DestinationYIncrement, (direction * (LineBytes - (span * 2))) & 0xFFFF);
                bus.WriteByte(Skew, ((to - from) & 15) | (isWord ? 0 : flags[index]));
                bus.WriteByte(Control, Busy);
                CyclesToEnd(bus);
                Dots(bus).Should().BeEquivalentTo(expected, $"from {from} to {to}");
            }
        }
    }

    /// <summary>
    ///  Without HOG the blitter has 64 bus cycles, then the 68000 the time of 64; with it, all of them.
    /// </summary>
    [TestMethod]
    public void TakesTurns()
    {
        StBus bus = StBoard.CreateMega();
        Prepare(bus, words: 200, lines: 1, halftone: 0, logic: 0xF);
        bus.WriteByte(Control, Busy);
        bus.BusHeldUntil.Should().Be(0);
        bus.RunTo(Start - 1);
        bus.ReadWord(XCount).Should().Be(200);
        bus.RunTo(Start + 252);
        bus.ReadWord(XCount).Should().Be(200 - 64);
        bus.BusHeldUntil.Should().Be(Start + 256);
        bus.RunTo(Start + 511);
        bus.ReadWord(XCount).Should().Be(200 - 64);
        bus.RunTo(Start + 512);
        bus.ReadWord(XCount).Should().Be(200 - 65);

        bus = StBoard.CreateMega();
        Prepare(bus, words: 200, lines: 1, halftone: 0, logic: 0xF);
        bus.WriteByte(Control, Busy | Hog);
        CyclesToEnd(bus).Should().Be(200);
    }

    /// <summary>
    ///  The first blitter cycle after a processor turn takes its slot even when no other chip is due there.
    /// </summary>
    [TestMethod]
    public void OnDemandBlitterTurn()
    {
        StBus bus = StBoard.CreateMega();
        Prepare(bus, words: 200, lines: 1, halftone: 0, logic: 0xF);
        bus.WriteByte(Control, Busy);

        for (ulong clock = 0; clock < Start + 512; clock += 4) { bus.PassTo(clock); }
        Assert.AreEqual(Start + 256, bus.BusHeldUntil);
        Assert.AreEqual(200 - 64, bus.ReadWord(XCount));

        bus.PassTo(Start + 512);
        Assert.AreEqual(Start + 516, bus.BusHeldUntil);
        Assert.AreEqual(200 - 65, bus.ReadWord(XCount));
    }

    /// <summary>
    ///  A shared-bus blit's read of ACSI status releases the MFP's disk input on that clock, not when the blit ends.
    /// </summary>
    [TestMethod]
    public void ReadingAcsiStatusReleasesTheDiskLine()
    {
        const uint dmaData = 0xFF_8604;
        const uint dmaMode = 0xFF_8606;
        StBus bus = StBoard.CreateMega();
        bus.HardDisks[0].Insert(new(new byte[512], isReadOnly: false));
        bus.WriteWord(dmaMode, 0x88);
        for (int i = 0; i < 6; i++)
        {
            bus.WriteWord(dmaData, 0);
            bus.WriteWord(dmaMode, 0x8A);
        }

        Prepare(bus, words: 64, lines: 1, halftone: 2, logic: 3);
        bus.WriteWord(SourceXIncrement, 0);
        bus.WriteWord(SourceAddress, (int)(dmaData >> 16));
        bus.WriteWord(SourceAddress + 2, (int)(dmaData & 0xFFFF));
        bus.RunTo(400);
        bus.WriteByte(Control, Busy);

        // The eager board at 51755fcba samples the disk line before the first destination write.
        bus.RunTo(407);
        bus.Mfp.Inputs.Should().Be(0xD8);
        for (ulong clock = 408; clock < 1172; clock += 4)
        {
            bus.RunTo(clock);
            bus.Mfp.Inputs.Should().Be(0xF8, "the disk line was released at clock 408, before clock {0}", clock);
        }

        bus.RunTo(1172);
        bus.Mfp.Inputs.Should().Be(0xF0);
    }

    /// <summary>
    ///  The 1990 manual's loop, which sets BUSY again as soon as the 68000 runs, takes turns of about 7 bus cycles.
    /// </summary>
    [TestMethod]
    public void RestartsEarly()
    {
        // LEA $FF8A3C,A2, MOVE.B #$80,(A2), then TAS (A2), NOP and BMI back, then an endless loop.
        byte[] rom = new byte[StModel.RomSize];
        byte[] vectors = [0x00, 0x00, 0x80, 0x00, 0x00, 0xFC, 0x00, 0x10];
        byte[] start = Convert.FromHexString("45F900FF8A3C14BC00804AD24E716BFA60FE");
        vectors.CopyTo(rom, 0);
        start.CopyTo(rom, 0x10);
        StMachine machine = new(StModel.MegaSt, rom, new byte[StKeyboard.RomSize]);
        StBus bus = machine.Bus;
        machine.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        Prepare(bus, words: 640, lines: 1, halftone: 0, logic: 0xF);
        StBlitter blitter = bus.Blitter ?? throw new AssertFailedException("No blitter.");
        while (!blitter.IsBusy) { machine.Step(); }
        ulong began = machine.Clock;
        while (blitter.IsBusy) { machine.Step(); }
        ((machine.Clock - began) / 4).Should().BeInRange(640 + (9 * 6), 640 + (9 * 9));

        // The loop ends once it finds BUSY clear.
        machine.Run(400);
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0xFC_001E, 0xFC_0024);
        blitter.IsBusy.Should().BeFalse();
    }

    /// <summary>
    ///  Clearing BUSY stops a transfer, and setting it again goes on with it, at once.
    /// </summary>
    [TestMethod]
    public void StopsAndGoesOn()
    {
        StBus bus = StBoard.CreateMega();
        Prepare(bus, words: 200, lines: 1, halftone: 0, logic: 0xF);
        bus.WriteByte(Control, Busy);
        bus.RunTo(Start + 252);
        bus.WriteByte(Control, 0);
        bus.RunTo(4096);
        bus.ReadWord(XCount).Should().Be(200 - 64);
        bus.WriteByte(Control, Busy);
        bus.RunTo(4096 + Start);
        bus.ReadWord(XCount).Should().Be(200 - 65);
    }

    /// <summary>
    ///  A cycle of the 68000's that has begun ends before the blitter has the bus.
    /// </summary>
    [TestMethod]
    public void WaitsForTheProcessorsCycle()
    {
        StBus bus = StBoard.CreateMega();
        Prepare(bus, words: 200, lines: 1, halftone: 0, logic: 0xF);
        bus.WriteByte(Control, Busy);
        bus.EndProcessorCycle(Start + 6);
        bus.RunTo(Start + 7);
        bus.ReadWord(XCount).Should().Be(200);
        bus.RunTo(Start + 8);
        bus.ReadWord(XCount).Should().Be(199);
    }

    /// <summary>
    ///  The blitter reads the ROM, can't write it or the first 8 bytes, and gets 1s where nothing answers.
    /// </summary>
    /// <param name="address">Where it reads.</param>
    /// <param name="value">What it gets.</param>
    [TestMethod]
    [DataRow(0xFC_0010u, 8)]
    [DataRow(0x00_0004u, 2)]
    [DataRow(0x80_0000u, 0xFFFF)]
    [DataRow(Chip, 0xFFFF)]
    public void ReadsTheWholeBus(uint address, int value)
    {
        StBus bus = StBoard.CreateMega();
        Prepare(bus, words: 1, lines: 1, halftone: 2, logic: 3);
        bus.WriteWord(SourceAddress, (int)(address >> 16));
        bus.WriteWord(SourceAddress + 2, (int)(address & 0xFFFF));
        bus.WriteByte(Control, Busy);
        CyclesToEnd(bus);
        bus.ReadWord(Destination).Should().Be(value);

        Prepare(bus, words: 1, lines: 1, halftone: 0, logic: 0);
        bus.WriteWord(DestinationAddress, (int)(address >> 16));
        bus.WriteWord(DestinationAddress + 2, (int)(address & 0xFFFF));
        int before = bus.Peek(address);
        bus.WriteByte(Control, Busy);
        CyclesToEnd(bus);
        bus.Peek(address).Should().Be((byte)before);
    }

    /// <summary>
    ///  The clock's registers are the odd bytes, their upper four bits 1s, and it counts the machine's time.
    /// </summary>
    [TestMethod]
    public void ClockCountsSeconds()
    {
        const uint clock = 0xFF_FC20;
        StBus bus = StBoard.CreateMega();
        (bus.Clock ?? throw new AssertFailedException("No clock.")).SetTime(new(1987, 12, 31, 23, 59, 58), 1980);
        bus.ReadWord(clock).Should().Be(0xFFF8);
        bus.ReadWord(clock + 2).Should().Be(0xFFF5);
        bus.Peek(clock + 1).Should().Be(0xF8);
        bus.RunTo(StMachine.ClocksPerSecond * 2);
        bus.ReadWord(clock).Should().Be(0xFFF0);
        bus.ReadWord(clock + (0xB * 2)).Should().Be(0xFFF8, "the year is 1988");
        bus.WriteByte(clock + 1, 0x37);
        bus.ReadWord(clock).Should().Be(0xFFF7);
    }

    // Sets the registers for a transfer from Source to Destination, whole words from left to right.
    private static void Prepare(StBus bus, int words, int lines, int halftone, int logic)
    {
        bus.WriteWord(SourceXIncrement, 2);
        bus.WriteWord(SourceYIncrement, 0);
        bus.WriteWord(SourceAddress, (int)(Source >> 16));
        bus.WriteWord(SourceAddress + 2, 0);
        for (uint i = 0; i < 6; i += 2) { bus.WriteWord(EndMask1 + i, 0xFFFF); }
        bus.WriteWord(DestinationXIncrement, 2);
        bus.WriteWord(DestinationYIncrement, 0);
        bus.WriteWord(DestinationAddress, (int)(Destination >> 16));
        bus.WriteWord(DestinationAddress + 2, 0);
        bus.WriteWord(XCount, words);
        bus.WriteWord(YCount, lines);
        bus.WriteByte(HalftoneOperation, halftone);
        bus.WriteByte(LogicOperation, logic);
        bus.WriteByte(Skew, 0);
    }

    // Runs a transfer to its end, a slot at a time, and gives the bus cycles it took.
    private static int CyclesToEnd(StBus bus)
    {
        StBlitter blitter = bus.Blitter ?? throw new AssertFailedException("No blitter.");
        ulong clock = bus.BusHeldUntil;
        int cycles = 0;
        for (int slots = 0; blitter.IsBusy; slots++)
        {
            slots.Should().BeLessThan(10_000);
            bus.RunTo(clock += 4);
            if (bus.BusHeldUntil == clock + 4) { cycles++; }
        }

        bus.RunTo(bus.BusHeldUntil);
        return cycles;
    }

    // Puts noise in both places, and gives the dots of the destination once the rectangle is copied there.
    private static bool[,] Fill(StBus bus, int from, int to, int width)
    {
        Random random = new(from + (to * 16) + (width * 256));
        for (uint i = 0; i < LineBytes * Lines; i += 2)
        {
            bus.WriteWord(Source + i, random.Next(0x1_0000));
            bus.WriteWord(Destination + i, random.Next(0x1_0000));
        }

        bool[,] dots = Dots(bus);
        for (int y = 0; y < Lines; y++)
        {
            for (int x = 0; x < width; x++) { dots[y, to + x] = Dot(bus, Source, from + x, y); }
        }

        return dots;
    }

    private static bool[,] Dots(StBus bus)
    {
        bool[,] dots = new bool[Lines, LineDots];
        for (int y = 0; y < Lines; y++)
        {
            for (int x = 0; x < LineDots; x++) { dots[y, x] = Dot(bus, Destination, x, y); }
        }

        return dots;
    }

    private static bool Dot(StBus bus, uint origin, int x, int y) =>
        (bus.Peek(origin + (uint)((y * LineBytes) + (x / 8))) & (0x80 >> (x & 7))) != 0;

    private static int[] Words(StBus bus, uint address, int count) =>
        [.. Enumerable.Range(0, count).Select(i => bus.ReadWord(address + ((uint)i * 2)))];
}
