// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's chips run on demand and at every slice, side by side.
/// </summary>
[TestClass]
public class StOnDemandTests
{
    /// <summary>
    ///  BLT_VERT times its Timer A launch from VBL, not from HBL. A sleeping CPU must see the
    ///  later level 4 even if it just passed the beginning of the line.
    /// </summary>
    /// <param name="id">The color machine.</param>
    /// <param name="slot">The first slot at or beyond the inferred sync edge.</param>
    [TestMethod]
    [DataRow("atarist", 56)]
    [DataRow("megast", 56)]
    [DataRow("stacy", 56)]
    [DataRow("atariste", 60)]
    [DataRow("megaste", 60)]
    public void BltVertVblDeadlineIsSeparateFromHbl(string id, int slot)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        StBus eager = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        StBus demand = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        if (model.IsAccelerated)
        {
            eager.WriteByte(0xFF_8E01, 0x14);
            demand.WriteByte(0xFF_8E01, 0x14);
        }

        eager.RunTo((ulong)slot - 1);
        demand.PassTo((ulong)slot - 1);
        Assert.AreEqual(2, eager.InterruptLevel);
        Assert.AreEqual(2, demand.LevelNow);
        eager.RunTo((ulong)slot);
        demand.PassTo((ulong)slot);
        Assert.AreEqual(4, eager.InterruptLevel);
        Assert.AreEqual(4, demand.LevelNow);
        Assert.AreEqual(eager.InterruptClock, demand.InterruptClock);
        Assert.AreEqual((ulong)slot, demand.InterruptClock);
    }

    /// <summary>
    ///  With HBL still pending, a line-one switch to 60 Hz cannot leave the board asleep until the old PAL VBL.
    /// </summary>
    [TestMethod]
    public void SteWakesForVblAfterLineOneShortensTheFrame()
    {
        const uint Sync = 0xFF_820A;
        const ulong PalFrame = 313 * 512;
        const ulong SwitchAt = 2 * PalFrame + 512 + 36;
        const ulong NextVbl = 2 * PalFrame + 512 + 262 * 508 + 60;
        StBus eager = StBoard.CreateSte();
        StBus demand = StBoard.CreateSte();
        M68000BusAccess write = M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, Sync);
        eager.Write(Sync, write, 0x0202);
        demand.Write(Sync, write, 0x0202);

        for (ulong clock = 4; clock < NextVbl; clock += 4)
        {
            eager.RunTo(clock);
            demand.PassTo(clock);
            if (clock is 68 or (PalFrame + 68) or (2 * PalFrame + 68))
            {
                AcknowledgeVbl(eager);
                AcknowledgeVbl(demand);
            }

            if (clock == SwitchAt)
            {
                Assert.AreEqual(2, eager.InterruptLevel);
                Assert.AreEqual(2, demand.LevelNow);
                eager.Write(Sync, write, 0);
                demand.Write(Sync, write, 0);
            }
        }

        Assert.AreEqual(2, eager.InterruptLevel);
        Assert.AreEqual(2, demand.LevelNow);
        eager.RunTo(NextVbl);
        demand.PassTo(NextVbl);
        Assert.AreEqual(4, eager.InterruptLevel);
        Assert.AreEqual(4, demand.LevelNow);
        Assert.AreEqual(NextVbl, eager.InterruptClock);
        Assert.AreEqual(NextVbl, demand.InterruptClock);
    }

    /// <summary>
    ///  ST-4081 Rev A sheets 26–28 put the monochrome VBL edge 4.5 clocks before line zero; the model delivers it at slot zero.
    /// </summary>
    /// <param name="id">The GST MCU board.</param>
    [TestMethod]
    [DataRow("atariste")]
    [DataRow("megaste")]
    public void GstMonochromeVblStaysAtSlotZero(string id)
    {
        const ulong Frame = 501 * 224;
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        StBus eager = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Monochrome);
        StBus demand = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Monochrome);
        foreach (StBus bus in (StBus[])[eager, demand])
        {
            bus.WriteByte(0xFF_8260, 2);
            if (model.IsAccelerated) { bus.WriteByte(0xFF_8E01, 0x14); }
        }

        eager.RunTo(8);
        demand.PassTo(8);
        AcknowledgeVbl(eager);
        AcknowledgeVbl(demand);
        eager.RunTo(Frame - 1);
        demand.PassTo(Frame - 1);
        Assert.AreEqual(2, eager.InterruptLevel);
        Assert.AreEqual(2, demand.LevelNow);
        eager.RunTo(Frame);
        demand.PassTo(Frame);
        Assert.AreEqual(4, eager.InterruptLevel);
        Assert.AreEqual(4, demand.LevelNow);
        Assert.AreEqual(Frame, eager.InterruptClock);
        Assert.AreEqual(Frame, demand.InterruptClock);
    }

    private static void AcknowledgeVbl(StBus bus) =>
        bus.Read(0xFF_FFF8, M68000BusAccess.ForByte(M68000FunctionCode.CpuSpace, 0xFF_FFF9), out _);

    /// <summary>
    ///  The inactive transition can be deferred, but changing AER must see its level at the write clock.
    /// </summary>
    [TestMethod]
    public void TimerBInactiveEdgeSettlesBeforePolarityChanges()
    {
        StBus bus = StBoard.Create();
        bus.RunToBeam(34, 52);
        ulong comparison = bus.Glue.NextSlot;
        bus.WriteByte(0xFF_FA21, 2);
        bus.WriteByte(0xFF_FA1B, 8);

        bus.PassTo(comparison + 4);
        Assert.IsGreaterThan(comparison + 17, bus.QuietUntil);
        bus.PassTo(comparison + 18);
        Assert.IsFalse(bus.Mfp.TimerBInput, "No slice was needed yet.");
        bus.WriteByte(0xFF_FA03, 8);
        Assert.IsTrue(bus.Mfp.TimerBInput);
        Assert.AreEqual(1, bus.ReadByte(0xFF_FA21));
    }

    /// <summary>
    ///  Both of a line's edges can pass before the board looks. The first still arrives, so that the second, on its way
    ///  when timer B starts, counts.
    /// </summary>
    [TestMethod]
    public void TimerBCountsAnEdgeAfterOneThatWasPassed()
    {
        StBus bus = StBoard.Create();
        bus.RunToBeam(34, 40);
        ulong line = bus.Glue.LineStart;
        bus.WriteByte(0xFF_8240, 0);
        bus.PassTo(line + 44);
        bus.PassTo(line + 380);
        Assert.AreEqual(48, bus.Glue.Position, "No slice was needed yet.");
        bus.WriteByte(0xFF_FA21, 2);
        bus.WriteByte(0xFF_FA1B, 8);
        bus.PassTo(line + 388);
        Assert.AreEqual(2, bus.ReadByte(0xFF_FA21));
        bus.PassTo(line + 389);
        Assert.AreEqual(1, bus.ReadByte(0xFF_FA21));
    }

    /// <summary>
    ///  Pulse width mode observes both transitions, even the one that would not count in event mode.
    /// </summary>
    [TestMethod]
    public void TimerBPulseWidthKeepsBothDeadlines()
    {
        StBus bus = StBoard.Create();
        bus.RunToBeam(34, 52);
        ulong comparison = bus.Glue.NextSlot;
        bus.WriteByte(0xFF_FA1B, 9);
        bus.PassTo(comparison + 4);
        Assert.AreEqual(comparison + 17, bus.QuietUntil);
    }

    /// <summary>
    ///  An idle processor that lets the board skip slots still sees the odd-clock Timer B deadline.
    /// </summary>
    [TestMethod]
    public void TimerBDeadlineMatchesEagerClocking()
    {
        StBus eager = StBoard.Create();
        StBus demand = StBoard.Create();
        foreach (StBus bus in (StBus[])[eager, demand])
        {
            bus.RunToBeam(34, 372);
            bus.WriteByte(0xFF_FA07, 1);
            bus.WriteByte(0xFF_FA13, 1);
            bus.WriteByte(0xFF_FA21, 1);
            bus.WriteByte(0xFF_FA1B, 8);
        }

        ulong comparison = eager.Glue.NextSlot;
        eager.RunTo(comparison);
        demand.PassTo(comparison);
        Assert.AreEqual(comparison + 17, demand.QuietUntil);
        eager.RunTo(comparison + 16);
        demand.PassTo(comparison + 16);
        Assert.AreEqual(eager.InterruptLevel, demand.LevelNow);
        Assert.IsLessThan(6, demand.LevelNow);
        eager.RunTo(comparison + 17);
        demand.PassTo(comparison + 17);
        Assert.AreEqual(eager.InterruptLevel, demand.LevelNow);
        Assert.AreEqual(6, demand.LevelNow);
    }

    /// <summary>
    ///  Random accesses to every chip have the same waits, values and interrupts, whether or not the chip was behind.
    /// </summary>
    /// <param name="id">The model.</param>
    [TestMethod]
    [DataRow("megast")]
    [DataRow("atariste")]
    [DataRow("megaste")]
    public void ChipsMatchEagerClocking(string id)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);

        // The keyboard sends the numbers from 2 on, as fast as its line takes them.
        byte[] keyboard = new byte[StKeyboard.RomSize];
        byte[] sends = [0x86, 5, 0x97, 0x10, 0x86, 2, 0x97, 0x11, 0xD6, 0x11, 0xC5, 0x20, 0x27, 0xFA, 0x97, 0x13, 0x4C, 0x20, 0xF5];
        sends.CopyTo(keyboard, 0);
        keyboard[^2] = 0xF0;
        StBus eager = new(model, StBoard.Rom(model.TosSize), keyboard);
        StBus lazy = new(model, StBoard.Rom(model.TosSize), keyboard);
        HashingAudioSink eagerSound = new();
        HashingAudioSink lazySound = new();
        eager.Audio.Sink = eagerSound;
        lazy.Audio.Sink = lazySound;
        byte[] image = new byte[80 * 2 * 9 * StBoard.SectorSize];
        new Random(1).NextBytes(image);
        eager.FloppyController.Insert(0, StBoard.Disk(image));
        lazy.FloppyController.Insert(0, StBoard.Disk(image));
        Random random = new(id.Length);
        int good = model.RamSize == 0x20_0000 ? 0xA : 5;
        ulong clock = 0;
        ulong frames = 0;
        int behind = 0;
        SetUp();
        for (int step = 0; step < 400_000; step++)
        {
            clock += (uint)random.Next(4, 9);
            eager.RunTo(clock);
            if (model.IsAccelerated) { lazy.PassMegaSteTo(clock); }
            else { lazy.PassTo(clock); }
            if (lazy.QuietUntil > clock) { behind++; }
            Assert.AreEqual(eager.InterruptLevel, lazy.LevelNow, $"Interrupt at {clock}");
            Assert.AreEqual(eager.BusHeldUntil, lazy.BusHeldUntil, $"Bus hold at {clock}");
            if (eager.Glue.Frames != frames)
            {
                frames = eager.Glue.Frames;
                lazy.EndBatch();

                // A character that nothing takes, or sound that repeats, would keep every slice running.
                if (model.IsEnhanced) { Write(0xFF_8901, 0); }
                eager.Ports.MidiSender.Clear();
                lazy.Ports.MidiSender.Clear();
                Assert.AreEqual(StBusTests.FrameHash(eager), StBusTests.FrameHash(lazy), $"Picture at {clock}");
            }

            // An access at every slice at first, and fewer as the run goes on.
            if (random.Next(step >> 11) != 0) { continue; }
            if (random.Next(2) == 0 && eager.InterruptLevel is 2 or 4 or 6)
            {
                Assert.AreEqual(eager.InterruptClock, lazy.InterruptClock);
                Read(0xFF_FFF1 | ((uint)eager.InterruptLevel << 1), M68000FunctionCode.CpuSpace);
                Assert.AreEqual(eager.InterruptLevel, lazy.LevelNow, $"Acknowledge at {clock}");
                continue;
            }

            Access();
            Assert.AreEqual(eager.InterruptLevel, lazy.LevelNow, $"Access at {clock}");
        }

        Assert.IsGreaterThan(50_000, behind, "The board must run behind for the test to see anything.");
        lazy.EndBatch();
        eager.Audio.Flush();
        lazy.Audio.Flush();
        Assert.AreEqual(eagerSound.Hash, lazySound.Hash);
        Assert.IsTrue(eager.MemoryController.Ram.SequenceEqual(lazy.MemoryController.Ram));
        Assert.AreEqual(StBusTests.FrameHash(eager), StBusTests.FrameHash(lazy));

        void Access()
        {
            switch (random.Next(28))
            {
                case 0 or 1:
                    Write(0xFF_8800, random.Next(14));
                    Write(0xFF_8802, random.Next(256));
                    break;
                case 2 or 3 or 4 or 5: Read(0xFF_FC00 + (uint)(2 * random.Next(2))); break;
                case 6: Write(0xFF_FC06, random.Next(256)); break;
                case 7: Read(0xFF_FC04 + (uint)(2 * random.Next(2))); break;
                case 8: Write(0xFF_FC04, random.Next(2) == 0 ? 0x95 : 0xB5); break;
                case 9: Write(0xFF_FC02, random.Next(256)); break;
                case 10: Write(0xFF_FC00, random.Next(3) == 0 ? 0xB6 : 0x96); break;
                case 21: Read(0xFF_8209); break;
                case 22:
                    // The 68901 sends a character with timer D for its clock.
                    Write(0xFF_FA1D, 1);
                    Write(0xFF_FA25, random.Next(1, 40));
                    Write(0xFF_FA29, 0x88);
                    Write(0xFF_FA2D, 1);
                    Write(0xFF_FA2F, random.Next(256));
                    break;
                case 23:
                    uint place = eager.MemoryController.VideoAddress + (uint)random.Next(-8, 4);
                    byte dots = (byte)random.Next(256);
                    if (place is > 0x1000 and < 0x8_0000)
                    {
                        Assert.AreEqual(eager.TryPoke(place, dots), lazy.TryPoke(place, dots));
                    }

                    break;
                case 24: Assert.AreEqual(eager.Peek(0xFF_8209), lazy.Peek(0xFF_8209)); break;
                case 25 when random.Next(20) == 0:
                    eager.Reset();
                    lazy.Reset();
                    SetUp();
                    break;
                case 26 when random.Next(4) == 0:
                    // The host changes disks between batches.
                    lazy.EndBatch();
                    bool eject = eager.FloppyController.Disk(0) is not null;
                    eager.FloppyController.Insert(0, eject ? null : StBoard.Disk(image));
                    lazy.FloppyController.Insert(0, eject ? null : StBoard.Disk(image));
                    break;
                case 11 when model.HasClock:
                    if (random.Next(3) == 0) { Write(0xFF_FC21, random.Next(10)); }
                    else { Read(0xFF_FC21); }
                    break;
                case 12:
                    byte note = (byte)random.Next(256);
                    eager.Ports.MidiSender.Send(note);
                    lazy.Ports.MidiSender.Send(note);
                    break;
                case 13:
                    Write(0xFF_8800, 14);
                    Write(0xFF_8802, random.Next(4) == 0 ? 7 : 4 | random.Next(2));
                    break;
                case 14: Sector(); break;
                case 15:
                    if (random.Next(4) == 0) { Write(0xFF_8606, 0x80, word: true); }
                    Read(0xFF_8604, word: true);
                    break;
                case 16:
                    Write(0xFF_8606, 0x80, word: true);
                    Write(0xFF_8604, random.Next(4) == 0 ? 0xD0 : random.Next(2) * 0x10, word: true);
                    break;
                case 17:
                    Write(0xFF_FA1B, random.Next(2) * 8);
                    if (model.IsEnhanced) { Write(0xFF_820F, random.Next(2) * 5); }
                    break;
                case 18:
                    // The same memory as the beam's, at another address when it is set up for other chips.
                    if (random.Next(4) == 0) { Write(0xFF_8001, random.Next(2) == 0 ? good : random.Next(12)); }
                    uint beam = eager.MemoryController.VideoAddress + (uint)(2 * random.Next(-4, 2));
                    uint other = random.Next(2) == 0 ? 0 : 0x200u << random.Next(4);
                    if (beam is > 0x1000 and < 0x8_0000) { Write(beam ^ other, random.Next(0x10000), word: true); }
                    break;
                case 19 when model.IsEnhanced:
                    Write(0xFF_8903, 1);
                    Write(0xFF_8913, 2 * random.Next(1, 40));
                    Write(0xFF_8921, 0x83);
                    Write(0xFF_890F, 1);
                    Write(0xFF_8901, random.Next(8) == 0 ? 3 : 1);
                    break;
                case 20 when model.IsEnhanced:
                    Write(0xFF_8924, 0x7FF, word: true);
                    Write(0xFF_8922, 0x400 | random.Next(1024), word: true);
                    break;
                default:
                    uint address = (uint)random.Next(0xFF_8000, 0x100_0000);
                    Assert.AreEqual(eager.Peek(address), lazy.Peek(address), $"Peek of ${address:X6} at {clock}");
                    if (model.IsEnhanced) { Read(0xFF_8922, word: true); }
                    break;
            }
        }

        void SetUp()
        {
            Write(0xFF_8001, good);
            Write(0xFF_8203, 0x10);
            Write(0xFF_FC00, 0x96);
            Write(0xFF_FC04, 0x95);
            foreach (uint mask in (uint[])[0xFF_FA09, 0xFF_FA15]) { Write(mask, 0xC0); }
            foreach (uint mask in (uint[])[0xFF_FA07, 0xFF_FA13]) { Write(mask, 0xA4); }
            Write(0xFF_FA17, 0x40);
            Write(0xFF_FA1F, 1);
            Write(0xFF_FA19, 8);
            if (model.IsAccelerated)
            {
                Write(0xFF_8E01, 0x14);
                Write(0xFF_8E0D, 0x60);
            }
        }

        void Sector()
        {
            Write(0xFF_8609, 2);
            Write(0xFF_860B, random.Next(256));
            Write(0xFF_860D, 0);
            foreach (int mode in (int[])[0x190, 0x90]) { Write(0xFF_8606, mode, word: true); }
            Write(0xFF_8604, 1, word: true);
            Write(0xFF_8606, 0x84, word: true);
            Write(0xFF_8604, random.Next(1, 10), word: true);
            Write(0xFF_8606, 0x80, word: true);
            Write(0xFF_8604, 0x88, word: true);
        }

        void Write(uint address, int value, bool word = false)
        {
            M68000BusAccess access = Kind(address, word);
            ushort data = (ushort)(word ? value : value * 0x101);
            Assert.AreEqual(eager.Write(address & ~1u, access, data), lazy.Write(address & ~1u, access, data));
        }

        void Read(uint address, M68000FunctionCode space = M68000FunctionCode.SupervisorData, bool word = false)
        {
            M68000BusAccess access = word ? Kind(address, word) : M68000BusAccess.ForByte(space, address);
            BusResponse response = eager.Read(address & ~1u, access, out ushort expected);
            Assert.AreEqual(response, lazy.Read(address & ~1u, access, out ushort actual), $"Read of ${address:X6} at {clock}");
            Assert.AreEqual(expected, actual, $"Read of ${address:X6} at {clock}");
        }

        static M68000BusAccess Kind(uint address, bool word) => word
            ? new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word)
            : M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address);
    }

    /// <summary>
    ///  The clock is caught up before it is read, and before it is set.
    /// </summary>
    [TestMethod]
    public void ClockCatchesUp()
    {
        StBus bus = StBoard.CreateMega();
        ulong clock = 0;
        PassTo(StMachine.ClocksPerSecond + 1000);
        Assert.AreEqual(1, bus.ReadByte(0xFF_FC21) & 0xF);
        PassTo((2 * StMachine.ClocksPerSecond) + 1000);
        bus.WriteByte(0xFF_FC21, 7);
        Assert.AreEqual(7, bus.ReadByte(0xFF_FC21) & 0xF);

        void PassTo(ulong end)
        {
            for (; clock <= end; clock += 8) { bus.PassTo(clock); }
        }
    }

    /// <summary>
    ///  Looking at a board before it has run doesn't start its first line.
    /// </summary>
    [TestMethod]
    public void PeekBeforeTheFirstSliceChangesNothing()
    {
        StBus bus = StBoard.Create();
        bus.Peek(0xFF_8209);
        Assert.AreEqual(0, bus.InterruptLevel);
        bus.Reset();
        bus.RunTo(0);
        Assert.AreEqual(2, bus.InterruptLevel);
    }
}
