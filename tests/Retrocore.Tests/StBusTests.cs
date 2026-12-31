// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.M68000;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's board: its decoding, bus errors, waits and interrupts, and the disk DMA.
/// </summary>
[TestClass]
public class StBusTests
{
    private const uint Mfp = 0xFF_FA00;
    private const uint DmaData = 0xFF_8604;
    private const uint DmaMode = 0xFF_8606;
    private const uint Buffer = 0x2000;
    private const string IdleFrame = "8DEBD72EA0D86BD9F74A77A2182C8E6FB4F1522F719EBCA7E586FBD7BDFEE26C";
    private const string DiskFrame = "15896F509D6EC14F1E7EFF734BA64B2BC8A7D9D33600B6B0DFD3FFF4FCD4DEC8";
    private const string ResetFrame = "9F9CC6B0BAE485BA264224BE664AC0CF60D479AA2B71A01845697EE729924DB4";

    private static readonly M68000BusAccess s_supervisor =
        new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);

    private static readonly M68000BusAccess s_user = new(M68000FunctionCode.UserData, M68000DataStrobes.Word);

    /// <summary>
    ///  The longer PSG burst does not change the waits for ordinary accesses or carry across an idle gap.
    /// </summary>
    [TestMethod]
    public void PsgSinglesAndPairsKeepTheirWaitBetweenBursts()
    {
        const uint Select = 0xFF_8800;
        const uint Data = 0xFF_8802;
        StBus bus = StBoard.Create();
        ulong clock = 0;
        Assert.AreEqual(4, Write(Select, s_supervisor));
        Assert.AreEqual(4, Write(Data, s_supervisor));
        Write(Select + 4, s_supervisor);
        clock += 4;
        Assert.AreEqual(4, Write(Data + 4, s_supervisor));
        Assert.AreEqual(4, Write(Select, s_supervisor));

        M68000BusAccess upper = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);
        for (int i = 0; i < 4; i++) { Assert.AreEqual(4, Write(Select + (uint)(2 * i), upper)); }
        bus.RunTo(clock);
        Assert.AreEqual(4, bus.Read(Select, s_supervisor, out _).WaitClocks);

        int Write(uint address, M68000BusAccess access)
        {
            bus.RunTo(clock);
            int wait = bus.Write(address, access, 0x0800).WaitClocks;
            clock += (uint)(4 + wait);
            return wait;
        }
    }

    /// <summary>
    ///  Each PSG access waits one board clock, independently of the strobes or the previous cycle.
    /// </summary>
    /// <param name="id">The board model.</param>
    [TestMethod]
    [DataRow("atariste")]
    [DataRow("megaste")]
    public void PsgWaitsOneClockBeforeTheNextAlignedRamAccess(string id)
    {
        const uint Select = 0xFF_8800;
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        ulong clock = 0;
        foreach (M68000DataStrobes strobes in (M68000DataStrobes[])[M68000DataStrobes.Word,
            M68000DataStrobes.Upper, M68000DataStrobes.Lower])
        {
            M68000BusAccess access = new(M68000FunctionCode.SupervisorData, strobes);
            bus.RunTo(clock);
            Assert.AreEqual(BusResponse.AcknowledgedAfter(1), bus.Read(Select, access, out _));
            clock += 5;
            bus.RunTo(clock);
            Assert.AreEqual(BusResponse.AcknowledgedAfter(1), bus.Write(Select + 4, access, 0x0808));
            clock += 5;
            bus.RunTo(clock);
            int alignment = bus.Read(0x1000, s_supervisor, out _).WaitClocks;
            Assert.AreEqual(2, alignment, "two PSG waits and the RAM alignment add one slot");
            clock += (uint)(4 + alignment);
        }
    }

    /// <summary>
    ///  Only the ST models report an empty drive or a just-inserted disk as write-protected in Type I status.
    /// </summary>
    [TestMethod]
    public void FloppyChangeStatusBelongsToTheSt()
    {
        const int WriteProtected = 0x40;
        WesternDigitalFloppyDiskController st = StBoard.Create().FloppyController;
        WesternDigitalFloppyDiskController other = new((int)StMachine.ClocksPerSecond, wd1772: true);
        foreach (WesternDigitalFloppyDiskController fdc in new[] { st, other })
        {
            int change = fdc == st ? WriteProtected : 0;
            fdc.Write(0, 0xD0);
            fdc.SelectDrive(0, 0);
            Status().Should().Be(change);
            FloppyDisk disk = new();
            fdc.Insert(0, disk);
            fdc.SelectDrive(0, 1);
            Status().Should().Be(change, "selecting another side does not deselect the drive");
            fdc.SelectDrive(-1, 0);
            Status().Should().Be(0);
            fdc.SelectDrive(0, 0);
            Status().Should().Be(0);
            disk.IsWriteProtected = true;
            Status().Should().Be(WriteProtected);

            int Status() => fdc.Read(0) & WriteProtected;
        }
    }

    /// <summary>
    ///  Irregular register and RAM accesses give the same wait, interrupt, counter and scanned picture as eager slices.
    /// </summary>
    /// <param name="seed">The access sequence.</param>
    /// <param name="enhanced">Whether to also exercise STE video.</param>
    [TestMethod]
    [DataRow(91, false)]
    [DataRow(573, true)]
    [DataRow(4281, true)]
    public void BoardSlicesMatchEagerClocking(int seed, bool enhanced)
    {
        StBus eager = enhanced ? StBoard.CreateSte() : StBoard.Create();
        StBus batched = enhanced ? StBoard.CreateSte() : StBoard.Create();
        Random random = new(seed);
        random.NextBytes(eager.MemoryController.Ram[..0x1_0000]);
        eager.MemoryController.Ram[..0x1_0000].CopyTo(batched.MemoryController.Ram);
        Write(0xFF_8001, 5);
        Write(0xFF_8203, 0x10);
        Write(0xFF_820A, 2);
        Write(Mfp + 7, 1);
        Write(Mfp + 0x13, 1);
        Write(Mfp + 0x21, 17);
        if (enhanced)
        {
            Write(0xFF_820F, 5);
            Write(0xFF_8265, 6);
        }

        ulong clock = 0;
        for (int step = 0; step < 68_000; step++)
        {
            clock += (uint)random.Next(4, 9);
            eager.RunTo(clock);
            batched.PassTo(clock);
            Assert.AreEqual(eager.InterruptLevel, batched.LevelNow, $"Interrupt at {clock}");
            Assert.AreEqual(eager.BusHeldUntil, batched.BusHeldUntil, $"Bus hold at {clock}");
            if (step % 79 == 0)
            {
                if (eager.InterruptLevel is 2 or 4)
                {
                    Assert.AreEqual(eager.InterruptClock, batched.InterruptClock);
                    uint address = 0xFF_FFF0 | ((uint)eager.InterruptLevel << 1);
                    CompareRead(address, M68000BusAccess.ForByte(M68000FunctionCode.CpuSpace, 1));
                }

                CompareRead(Mfp + 0x21, M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, 1));
                CompareRead(0xFF_8209, M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, 1));
            }

            switch (random.Next(70))
            {
                case 0:
                    Write(0xFF_8240 + ((uint)random.Next(16) * 2), random.Next(0x1000), word: true);
                    break;
                case 1:
                    Write(0xFF_8260, random.Next(3));
                    break;
                case 2:
                    Write(0xFF_820A, random.Next(2) * 2);
                    break;
                case 3:
                    Write(Mfp + 0x1B, random.Next(2) == 0 ? 8 : 9);
                    break;
                case >= 4 and <= 35:
                    uint address = eager.MemoryController.VideoAddress + (uint)(2 * random.Next(-20, 6));
                    if (address is >= 0x100 and < 0xF_FFFE) { Write(address, random.Next(0x10000), word: true); }
                    break;
            }
        }

        batched.EndBatch();
        Assert.AreEqual(eager.MemoryController.VideoAddress, batched.MemoryController.VideoAddress);
        Assert.AreEqual(FrameHash(eager), FrameHash(batched));

        void Write(uint address, int value, bool word = false)
        {
            M68000BusAccess access = word ? s_supervisor : M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address);
            ushort data = (ushort)(word ? value : value * 0x101);
            Assert.AreEqual(eager.Write(address & ~1u, access, data), batched.Write(address & ~1u, access, data));
        }

        void CompareRead(uint address, M68000BusAccess access)
        {
            BusResponse response = eager.Read(address & ~1u, access, out ushort data);
            Assert.AreEqual(response, batched.Read(address & ~1u, access, out ushort actual));
            Assert.AreEqual(data, actual, $"Read from ${address:X6} at {clock}");
        }
    }

    /// <summary>
    ///  After the pending interrupts are acknowledged, the next horizontal blank raises level 2 on its first clock.
    /// </summary>
    [TestMethod]
    public void OnDemandHorizontalBlank()
    {
        StBus bus = StBoard.Create();
        bus.PassTo(0);
        Assert.AreEqual(2, bus.LevelNow);
        M68000BusAccess acknowledge = M68000BusAccess.ForByte(M68000FunctionCode.CpuSpace, 1);
        bus.PassTo(56);
        Assert.AreEqual(4, bus.LevelNow);
        bus.Read(0xFF_FFF8, acknowledge, out _);
        Assert.AreEqual(2, bus.InterruptLevel);
        bus.Read(0xFF_FFF4, acknowledge, out _);
        for (ulong clock = 60; clock < 508; clock += 4)
        {
            bus.PassTo(clock);
            Assert.AreEqual(0, bus.LevelNow, $"Interrupt at {clock}");
        }

        bus.PassTo(508);
        Assert.AreEqual(2, bus.LevelNow);
        Assert.AreEqual(508UL, bus.InterruptClock);
    }

    /// <summary>
    ///  A host MIDI input wakes a board that otherwise has no work due at the next ACIA clock.
    /// </summary>
    /// <returns>A task that waits for the host input.</returns>
    [TestMethod]
    public async Task HostMidiWakesDeferredPorts()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_FC04, 0x95);
        for (ulong clock = 0; clock <= 60; clock += 4) { bus.PassTo(clock); }
        Assert.AreEqual(0, bus.MidiAcia.Status & 1);
        await Task.Run(() => bus.Ports.MidiSender.Send(0x91));
        bus.PassTo(64);
        Assert.AreEqual(1, bus.MidiAcia.Status & 1);
        Assert.AreEqual(0x91, bus.ReadByte(0xFF_FC06));
    }

    /// <summary>
    ///  Each block, at its ends.
    /// </summary>
    /// <param name="first">The first address.</param>
    /// <param name="last">The last address.</param>
    /// <param name="area">What answers both.</param>
    [TestMethod]
    [DataRow(0x00_0000u, 0x3F_FFFFu, StMemoryArea.Ram)]
    [DataRow(0x40_0000u, 0xF9_FFFFu, StMemoryArea.None)]
    [DataRow(0xFA_0000u, 0xFB_FFFFu, StMemoryArea.Cartridge)]
    [DataRow(0xFC_0000u, 0xFE_FFFFu, StMemoryArea.Rom)]
    [DataRow(0xFF_0000u, 0xFF_7FFFu, StMemoryArea.None)]
    [DataRow(0xFF_8000u, 0xFF_800Fu, StMemoryArea.MemoryController)]
    [DataRow(0xFF_8200u, 0xFF_820Fu, StMemoryArea.MemoryController)]
    [DataRow(0xFF_8240u, 0xFF_827Fu, StMemoryArea.Shifter)]
    [DataRow(0xFF_8604u, 0xFF_8607u, StMemoryArea.Dma)]
    [DataRow(0xFF_8608u, 0xFF_860Fu, StMemoryArea.MemoryController)]
    [DataRow(0xFF_8800u, 0xFF_88FFu, StMemoryArea.Sound)]
    [DataRow(0xFF_8A00u, 0xFF_8AFFu, StMemoryArea.None)]
    [DataRow(0xFF_FA00u, 0xFF_FA3Fu, StMemoryArea.Mfp)]
    [DataRow(0xFF_FC00u, 0xFF_FDFFu, StMemoryArea.Acia)]
    [DataRow(0xFF_FE00u, 0xFF_FFFFu, StMemoryArea.None)]
    public void Decoding(uint first, uint last, StMemoryArea area)
    {
        StBus bus = StBoard.Create();
        bus.Area(first).Should().Be(area);
        bus.Area(last).Should().Be(area);
        bus.Area(last | 0xFF00_0000).Should().Be(area, "the 68000 has 24 address lines");
    }

    /// <summary>
    ///  The first 8 bytes read as the ROM's, and memory's ninth byte is its own.
    /// </summary>
    [TestMethod]
    public void ResetVectorsAreTheRoms()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8001, 0x05);
        bus.ReadWord(6).Should().Be(3);
        bus.ReadWord(0xFC_0006).Should().Be(3);
        bus.ReadWord(0xFE_FFFE).Should().Be(0x7FFF);
        bus.WriteWord(8, 0xABCD);
        bus.ReadWord(8).Should().Be(0xABCD);
        bus.ResetProgramCounter.Should().Be(0x0002_0003);
        bus.Peek(7).Should().Be(3);
        bus.TryPoke(7, 1).Should().BeFalse();
    }

    /// <summary>
    ///  The boot ROM's 16 KB repeat through its select line's 64 KB, and the rest of the ROM's space is empty.
    /// </summary>
    [TestMethod]
    public void BootRomRepeats()
    {
        StBus bus = new(StModel.St, StBoard.Rom().AsSpan(0, StModel.BootRomSize), new byte[StKeyboard.RomSize]);
        bus.ReadWord(0xFC_0010).Should().Be(8);
        bus.ReadWord(0xFC_C010).Should().Be(8);
        bus.ReadWord(0xFD_0010).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  A cartridge is at <c>$FA0000</c>, and the empty port reads as 1s.
    /// </summary>
    [TestMethod]
    public void CartridgePort()
    {
        StBus bus = StBoard.Create();
        bus.ReadWord(0xFA_0000).Should().Be(0xFFFF);
        bus.CartridgePort.Insert(new([0xAB, 0xCD, 0xEF, 0x42]), "test", "ROM");
        bus.ReadWord(0xFA_0002).Should().Be(0xEF42);
        bus.ReadWord(0xFA_0004).Should().Be(0xFFFF);
        foreach (int size in (int[])[0, 3, StCartridge.MaximumSize + 2])
        {
            Action wrong = () => _ = new StCartridge(new byte[size]);
            wrong.Should().Throw<ArgumentException>();
        }

        bus.CartridgePort.Eject().Should().BeTrue();
        bus.ReadWord(0xFA_0002).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  The rest of the STE's sound block has no registers and no bus error, by which a program can tell it from an ST.
    /// </summary>
    [TestMethod]
    public void SteSoundBlockHasNoBusErrors()
    {
        StBus ste = StBoard.CreateSte();
        StBus st = StBoard.Create();
        foreach (uint address in (uint[])[0xFF_8926, 0xFF_893E])
        {
            ste.Write(address, s_supervisor, 0x7FFF).Ending.Should().NotBe(BusEnding.BusError);
            ste.Read(address, s_supervisor, out ushort value).Ending.Should().NotBe(BusEnding.BusError);
            value.Should().Be(0xFFFF);
            st.Write(address, s_supervisor, 0x7FFF).Ending.Should().Be(BusEnding.BusError);
        }

        ste.Write(0xFF_8940, s_supervisor, 0).Ending.Should().Be(BusEnding.BusError);
    }

    /// <summary>
    ///  The GLUE's bus errors: what only a supervisor may use, writes to a ROM, bytes of the DMA's words, and, after 64
    ///  clocks, an address nothing answers.
    /// </summary>
    [TestMethod]
    public void BusErrors()
    {
        StBus bus = StBoard.Create();
        bus.Read(0x7FE, s_user, out _).Ending.Should().Be(BusEnding.BusError);
        bus.Write(0x7FE, s_user, 0).Ending.Should().Be(BusEnding.BusError);
        bus.Read(0x800, s_user, out _).Ending.Should().Be(BusEnding.Acknowledged);
        bus.Read(0xFC_0000, s_user, out _).Ending.Should().Be(BusEnding.Acknowledged);
        bus.Read(0xFF_8240, s_user, out _).Ending.Should().Be(BusEnding.BusError);
        bus.Read(0xFF_8240, s_supervisor, out _).Ending.Should().Be(BusEnding.Acknowledged);

        bus.Write(0xFC_0000, s_supervisor, 0).Ending.Should().Be(BusEnding.BusError);
        bus.Write(0xFA_0000, s_supervisor, 0).Ending.Should().Be(BusEnding.BusError);
        bus.Write(0, s_supervisor, 0).Ending.Should().Be(BusEnding.BusError);
        bus.Write(8, s_supervisor, 0).Ending.Should().Be(BusEnding.Acknowledged);

        M68000BusAccess odd = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);
        bus.Read(DmaMode, odd, out _).Ending.Should().Be(BusEnding.BusError);
        bus.Write(DmaData, odd, 0).Ending.Should().Be(BusEnding.BusError);

        bus.ReadWord(0xFC_0010).Should().Be(8);
        bus.Read(0x40_0000, s_supervisor, out _).Should().Be(BusResponse.BusError.Delayed(60));
        bus.LastValue.Should().Be(0xFFFF);
        bus.Write(0xFF_8A00, s_supervisor, 0).Should().Be(BusResponse.BusError.Delayed(60));
    }

    /// <summary>
    ///  Memory answers in the next slot of four clocks, the ROM at once, and the 6850s in time with E.
    /// </summary>
    /// <param name="clock">The clock the cycle starts at.</param>
    /// <param name="memory">Memory's wait.</param>
    /// <param name="acia">The 6850s'.</param>
    [TestMethod]
    [DataRow(40, 0, 6)]
    [DataRow(41, 3, 15)]
    [DataRow(42, 2, 14)]
    [DataRow(47, 1, 9)]
    [DataRow(48, 0, 8)]
    public void Waits(int clock, int memory, int acia)
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8001, 5);
        bus.RunTo((ulong)clock);
        bus.Read(0x1000, s_supervisor, out _).Should().Be(BusResponse.AcknowledgedAfter(memory));
        bus.Read(0xFF_8240, s_supervisor, out _).Should().Be(BusResponse.AcknowledgedAfter(memory));
        bus.Read(0xFC_0000, s_supervisor, out _).Should().Be(BusResponse.Acknowledged);
        bus.Read(0xFF_FC00, s_supervisor, out _).Should().Be(BusResponse.Peripheral.Delayed(acia));
    }

    /// <summary>
    ///  Direct RAM and ROM reads ignore unused address lines and report the original address and strobes.
    /// </summary>
    [TestMethod]
    public void DirectReadsReportTheActualBusCycle()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8001, 5);
        bus.WriteWord(0x800, 0x1234);
        bus.ReadWord(0).Should().Be(0);
        M68000BusAccess lower = new(M68000FunctionCode.UserProgram, M68000DataStrobes.Lower);
        Check(0x1200_0801, 0x1234);
        Check(0x12FC_0011, 8);
        bus.Read(0x7FF, lower, out _).Ending.Should().Be(BusEnding.BusError);
        bus.LastValue.Should().Be(0xFFFF);

        void Check(uint address, ushort expected)
        {
            bus.Read(address, lower, out ushort value).Ending.Should().Be(BusEnding.Acknowledged);
            value.Should().Be(expected);
            bus.LastAddress.Should().Be(address);
            bus.LastValue.Should().Be(expected);
            bus.LastStrobes.Should().Be(M68000DataStrobes.Lower);
            bus.LastWasProgram.Should().BeTrue();
        }
    }

    /// <summary>
    ///  Timer B counts the display's lines, and its interrupt comes at level 6 with the 68901's vector; level 4 takes
    ///  the autovector.
    /// </summary>
    [TestMethod]
    public void TimerBCountsLines()
    {
        StBus bus = StBoard.Create();
        bus.RunToBeam(0);
        bus.RunToBeam(0);
        bus.WriteByte(Mfp + 0x17, 0x40);
        bus.WriteByte(Mfp + 0x07, 0x01);
        bus.WriteByte(Mfp + 0x13, 0x01);
        bus.WriteByte(Mfp + 0x21, 5);
        bus.WriteByte(Mfp + 0x1B, 8);
        bus.RunToBeam(34 + 4, 372);
        ulong comparison = bus.Glue.NextSlot;
        // The previous four falling edges have counted; the fifth reloads and raises the interrupt.
        bus.RunTo(comparison + 16);
        bus.ReadByte(Mfp + 0x21).Should().Be(1);
        (bus.ReadByte(Mfp + 0x0B) & 1).Should().Be(0);
        bus.InterruptLevel.Should().BeLessThan(6);
        bus.RunTo(comparison + 17);
        bus.ReadByte(Mfp + 0x21).Should().Be(5);
        (bus.ReadByte(Mfp + 0x0B) & 1).Should().Be(1);
        bus.InterruptLevel.Should().Be(6);

        M68000BusAccess acknowledge = new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);
        bus.Read(0xFF_FFFD, acknowledge, out ushort vector).Ending.Should().Be(BusEnding.Acknowledged);
        (vector & 0xFF).Should().Be(0x48);
        bus.InterruptLevel.Should().BeLessThan(6);
        bus.Read(0xFF_FFFD, acknowledge, out _).Ending.Should().Be(BusEnding.BusError, "it is spurious now");
        bus.Glue.VerticalInterrupt.Should().BeTrue();
        bus.Read(0xFF_FFF9, acknowledge, out _).Ending.Should().Be(BusEnding.Peripheral);
        bus.Glue.VerticalInterrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The line-end event that drives Cuddly's palette handler counts after the display comparison, not on it.
    ///  The rising-edge case uses the same Timer B input path.
    /// </summary>
    /// <param name="rising">Whether the MFP selects the rising edge.</param>
    /// <param name="position">The GLUE comparison clock in the line.</param>
    [TestMethod]
    [DataRow(true, 52)]
    [DataRow(false, 372)]
    public void CuddlyTimerBCountsOnDelayedDisplayEdge(bool rising, int position)
    {
        StBus bus = StBoard.Create();
        bus.RunToBeam(34, position);
        ulong comparison = bus.Glue.NextSlot;
        bus.WriteByte(Mfp + 0x03, rising ? (byte)8 : (byte)0);
        bus.WriteByte(Mfp + 0x21, 2);
        bus.WriteByte(Mfp + 0x1B, 8);

        bus.RunTo(comparison + 16);
        bus.ReadByte(Mfp + 0x21).Should().Be(2);
        bus.RunTo(comparison + 17);
        bus.ReadByte(Mfp + 0x21).Should().Be(1);
    }

    /// <summary>
    ///  A four-clock low pulse between two monochrome lines is rejected by the delayed input.
    /// </summary>
    [TestMethod]
    public void TimerBRejectsShortDisplayPulse()
    {
        StBus bus = StBoard.Create(StMonitor.Monochrome);
        bus.WriteByte(0xFF_8260, 2);
        bus.RunToBeam(35, 160);
        bus.Mfp.TimerBInput.Should().BeTrue();
        bus.WriteByte(Mfp + 0x21, 2);
        bus.WriteByte(Mfp + 0x1B, 8);
        bus.WriteByte(0xFF_8260, 0);
        bus.RunToBeam(35, 168);
        bus.WriteByte(0xFF_8260, 2);

        bus.RunToBeam(36);
        bus.Glue.DisplayEnabled.Should().BeFalse();
        ulong line = bus.Glue.NextSlot;
        bus.RunTo(line + 4);
        bus.Glue.DisplayEnabled.Should().BeTrue();
        bus.RunTo(line + 21);
        bus.ReadByte(Mfp + 0x21).Should().Be(2);
    }

    /// <summary>
    ///  Reset clears the timer controls but does not stop a display edge already on its way to the input.
    /// </summary>
    [TestMethod]
    public void TimerBDisplayEdgeSurvivesReset()
    {
        StBus bus = StBoard.Create();
        bus.RunToBeam(34, 372);
        ulong comparison = bus.Glue.NextSlot;
        bus.RunTo(comparison + 2);
        bus.Reset();
        bus.WriteByte(Mfp + 0x21, 2);
        bus.WriteByte(Mfp + 0x1B, 8);

        bus.RunTo(comparison + 16);
        bus.ReadByte(Mfp + 0x21).Should().Be(2);
        bus.RunTo(comparison + 17);
        bus.ReadByte(Mfp + 0x21).Should().Be(1);
    }

    /// <summary>
    ///  The 68901's lines: the monochrome monitor's pulls bit 7 low, and what is on the ports BUSY, DCD and CTS.
    /// </summary>
    [TestMethod]
    public void MonitorIsDetected()
    {
        StBoard.Create().ReadByte(Mfp + 1).Should().Be(0xF8);
        StBoard.Create(StMonitor.Monochrome).ReadByte(Mfp + 1).Should().Be(0x78);
    }

    /// <summary>
    ///  The sound chip's registers read and write through its two addresses, and its port A selects the drive and side.
    /// </summary>
    [TestMethod]
    public void SoundChipSelectsTheDrive()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8800, 7);
        bus.WriteByte(0xFF_8802, 0xC0);
        bus.ReadByte(0xFF_8800).Should().Be(0xC0);
        bus.WriteByte(0xFF_8800, 14);
        bus.WriteByte(0xFF_8802, 0b101);
        (bus.FloppyController.SelectedDrive, bus.FloppyController.Side).Should().Be((0, 0));
        bus.WriteByte(0xFF_8802, 0b010);
        (bus.FloppyController.SelectedDrive, bus.FloppyController.Side).Should().Be((1, 1));
        bus.WriteByte(0xFF_8802, 0b111);
        bus.FloppyController.SelectedDrive.Should().Be(-1);
    }

    /// <summary>
    ///  The printer takes port B's byte as port A's strobe falls, and only then.
    /// </summary>
    [TestMethod]
    public void PrinterTakesABytePerStrobe()
    {
        StBus bus = StBoard.Create();

        // As TOS starts: port A becomes an output while its register is still 0.
        SetSoundRegister(bus, 7, 0xC0);
        SetSoundRegister(bus, 14, 0x27);
        foreach (byte value in "ST"u8)
        {
            SetSoundRegister(bus, 15, value);
            SetSoundRegister(bus, 14, 0x07);
            SetSoundRegister(bus, 14, 0x07);
            SetSoundRegister(bus, 14, 0x27);
        }

        bus.Ports.Printer.Held.SequenceEqual("ST"u8).Should().BeTrue();
    }

    /// <summary>
    ///  The serial port sends and receives at timer D's rate: at 9,600 baud a character takes 10 bits, 8,344 clocks.
    /// </summary>
    [TestMethod]
    public void SerialPortSendsAndReceives()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(Mfp + 0x25, 2);
        bus.WriteByte(Mfp + 0x1D, 1);
        bus.WriteByte(Mfp + 0x29, 0x88);
        bus.WriteByte(Mfp + 0x2B, 1);
        bus.WriteByte(Mfp + 0x2D, 1);
        bus.WriteByte(Mfp + 0x2F, 0x41);
        ulong start = bus.Glue.NextSlot;
        while (bus.Ports.Serial.Held.IsEmpty && bus.Glue.NextSlot < start + 100_000) { bus.RunTo(bus.Glue.NextSlot); }
        (bus.Glue.NextSlot - start).Should().BeInRange(8344, 9200);
        bus.Ports.Serial.Held.SequenceEqual("A"u8).Should().BeTrue();

        bus.Ports.SerialSender.Send("Hi"u8);
        ReadSoon(Mfp + 0x2B, Mfp + 0x2F, 0x80).Should().Be('H');
        start = bus.Glue.NextSlot;
        ReadSoon(Mfp + 0x2B, Mfp + 0x2F, 0x80).Should().Be('i');
        (bus.Glue.NextSlot - start).Should().BeInRange(8200, 8500);

        // MIDI's 6850, at 31,250 baud: 2,560 clocks a byte.
        bus.WriteByte(0xFF_FC04, 3);
        bus.WriteByte(0xFF_FC04, 0x15);
        bus.WriteByte(0xFF_FC06, 0x90);
        start = bus.Glue.NextSlot;
        while (bus.Ports.Midi.Held.IsEmpty && bus.Glue.NextSlot < start + 100_000) { bus.RunTo(bus.Glue.NextSlot); }
        (bus.Glue.NextSlot - start).Should().BeInRange(2500, 5200);
        bus.Ports.Midi.Held.SequenceEqual<byte>([0x90]).Should().BeTrue();
        bus.Ports.MidiSender.Send([0xFE, 0xF8]);
        ReadSoon(0xFF_FC04, 0xFF_FC06, 1).Should().Be(0xFE);
        ReadSoon(0xFF_FC04, 0xFF_FC06, 1).Should().Be(0xF8);

        int ReadSoon(uint status, uint data, int full)
        {
            ulong end = bus.Glue.NextSlot + 100_000;
            while ((bus.ReadByte(status) & full) == 0 && bus.Glue.NextSlot < end) { bus.RunTo(bus.Glue.NextSlot); }
            return bus.ReadByte(data);
        }
    }

    /// <summary>
    ///  One input at a time after a quiet interval, sampled before any I/O read can refresh the MFP's lines.
    /// </summary>
    /// <param name="input">The only input given after the board settles.</param>
    /// <param name="expected">Trace, PCM and scanned frame hashes from the eager board at 51755fcba.</param>
    [TestMethod]
    [DataRow("serial", "23F03822FEA70570/3C019244AE7A1211/" + IdleFrame)]
    [DataRow("midi", "579A0835D0FBD295/3C019244AE7A1211/" + IdleFrame)]
    [DataRow("printer", "176548E7CB0D4DC6/4E1C943E3D312E49/" + IdleFrame)]
    [DataRow("acia", "E767FB5F6A78B805/3C019244AE7A1211/" + IdleFrame)]
    [DataRow("key", "3BC0429E67AA0B13/3C019244AE7A1211/" + IdleFrame)]
    [DataRow("mouse", "9B57B9D7A59B3A5B/3C019244AE7A1211/" + IdleFrame)]
    [DataRow("joystick", "5CAEF29E6D1AC33E/3C019244AE7A1211/" + IdleFrame)]
    [DataRow("floppy", "41398B1EA9159F7C/B60611247AD18C67/" + DiskFrame)]
    [DataRow("hard disk", "7F7D207CE6A7F184/3C019244AE7A1211/" + DiskFrame)]
    [DataRow("reset", "E29882F53489BFBB/76C4DF92EB190AD5/" + ResetFrame)]
    public void IsolatedInputTrace(string input, string expected)
    {
        StBus bus = new(StModel.St, StBoard.Rom(), StSdkModules.BuildKeyboard(directory: null));
        bus.WriteByte(0xFF_8001, 0x05);
        bus.WriteByte(0xFF_820A, 2);
        bus.WriteWord(0xFF_8240, 0x0421);
        SetSoundRegister(bus, 0, 31);
        SetSoundRegister(bus, 8, 15);
        SetSoundRegister(bus, 7, 0xFE);
        SetSoundRegister(bus, 14, 0x25);
        bus.WriteByte(Mfp + 0x25, 2);
        bus.WriteByte(Mfp + 0x1D, 1);
        bus.WriteByte(Mfp + 0x29, 0x88);
        bus.WriteByte(Mfp + 0x2B, 1);
        bus.WriteByte(Mfp + 0x07, 0x18);
        bus.WriteByte(Mfp + 0x09, 0x40);
        bus.WriteByte(Mfp + 0x13, 0x18);
        bus.WriteByte(Mfp + 0x15, 0x40);
        bus.WriteByte(0xFF_FC00, 0x96);
        bus.WriteByte(0xFF_FC04, 0x95);
        if (input == "joystick") { bus.WriteByte(0xFF_FC02, 0x14); }
        if (input == "floppy")
        {
            StartDma(bus, write: false);
            bus.WriteWord(DmaMode, 0x080);
            bus.WriteWord(DmaData, 0x80);
        }

        if (input == "hard disk")
        {
            bus.HardDisks[0].Insert(new(StBoard.FormattedImage(), isReadOnly: false));
            StartDma(bus, write: false);
        }

        ulong clock = 0;
        while (clock < 800_257)
        {
            bus.RunTo(clock += 257);
            if ((bus.KeyboardAcia.Status & 1) != 0) { bus.ReadByte(0xFF_FC02); }
        }

        switch (input)
        {
            case "serial":
                bus.Ports.SerialSender.Send("Hi"u8);
                break;
            case "midi":
                bus.Ports.MidiSender.Send([0xFE, 0xF8]);
                break;
            case "printer":
                Centronics779Printer printer = new(bus.Ports.PrinterPort.TicksPerSecond, "Test");
                printer.Strobe((byte)'\n');
                bus.Ports.PrinterPort.Connect(printer);
                break;
            case "acia":
                bus.WriteByte(0xFF_FC02, 0x16);
                break;
            case "key":
                bus.Keyboard.SetKey(StKey.Space, down: true);
                break;
            case "mouse":
                bus.Keyboard.MoveMouse(5, -3);
                break;
            case "joystick":
                bus.Keyboard.Joystick1 = StJoystick.Right | StJoystick.Fire;
                break;
            case "floppy":
                bus.FloppyController.Insert(0, StBoard.Disk(StBoard.FormattedImage()));
                break;
            case "hard disk":
                bus.WriteWord(DmaMode, 0x88);
                byte[] command = [8, 0, 0, 0, 1, 0];
                for (int i = 0; i < command.Length; i++)
                {
                    bus.WriteWord(DmaData, command[i]);
                    bus.WriteWord(DmaMode, i == 5 ? 0 : 0x8A);
                }

                break;
            case "reset":
                bus.Reset();
                break;
        }

        HashingAudioSink audio = new();
        bus.Audio.Sink = audio;
        ulong hash = HashingAudioSink.Offset;
        int step = input == "floppy" ? 127 : 7;
        ulong duration = input == "floppy" ? 12_000_000UL : input == "printer" ? 600_000UL : 200_000UL;
        ulong end = clock + duration;
        while (clock < end)
        {
            bus.RunTo(clock += (uint)step);
            Mix(bus.Mfp.Inputs);
            Mix((uint)bus.InterruptLevel);
            Mix(bus.Dma.Status);
            Mix(bus.MemoryController.DmaAddress);
            Mix((uint)bus.BusHeldUntil);
            Mix(bus.KeyboardAcia.Status);
            Mix(bus.MidiAcia.Status);
            if ((bus.KeyboardAcia.Status & 1) != 0) { Mix((uint)bus.ReadByte(0xFF_FC02)); }
            if ((bus.MidiAcia.Status & 1) != 0) { Mix((uint)bus.ReadByte(0xFF_FC06)); }
            if ((bus.Peek(Mfp + 0x2B) & 0x80) != 0) { Mix((uint)bus.ReadByte(Mfp + 0x2F)); }
        }

        foreach (byte value in bus.MemoryController.Ram.Slice((int)Buffer, 512)) { Mix(value); }
        bus.Audio.Flush();
        string actual = $"{hash:X16}/{audio.Hash:X16}/{FrameHash(bus)}";
        Assert.AreEqual(expected, actual, $"Trace for {input}");

        void Mix(uint value) => hash = (hash ^ value) * 0x0000_0100_0000_01B3;
    }

    /// <summary>
    ///  Computes the hash of the last scanned frame.
    /// </summary>
    /// <param name="bus">The board that scanned the frame.</param>
    /// <returns>The frame's hash.</returns>
    internal static string FrameHash(StBus bus)
    {
        byte[] frame = new byte[bus.Shifter.Width * bus.Shifter.Height * 4];
        bus.Shifter.Render(frame, scanned: true);
        return Convert.ToHexString(SHA256.HashData(frame));
    }

    /// <summary>
    ///  The DMA reads a sector to memory and writes one from it, 16 bytes at a time, as the specification's sequence
    ///  has a program do it, and the controller's interrupt is on the 68901's bit 5.
    /// </summary>
    [TestMethod]
    public void DmaMovesSectors()
    {
        byte[] image = StBoard.FormattedImage();
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8001, 0x05);
        FloppyDisk disk = StBoard.Disk(image);
        bus.FloppyController.Insert(0, disk);
        SelectDriveA(bus);

        StartDma(bus, write: false);
        bus.WriteWord(DmaMode, 0x080);
        bus.WriteWord(DmaData, 0x80);
        RunUntilInterrupt(bus);
        bus.MemoryController.Ram.Slice((int)Buffer, 512).SequenceEqual(image.AsSpan(0, 512)).Should().BeTrue();
        bus.MemoryController.DmaAddress.Should().Be(Buffer + 512);
        bus.ReadWord(DmaMode).Should().Be(0xFF01, "no sectors are left, and there is no error");
        bus.BusHeldUntil.Should().BeGreaterThan(0);

        // The status has the motor on and no error, and reading it ends the interrupt.
        bus.ReadWord(DmaData).Should().Be(0xFF80);
        (bus.ReadByte(Mfp + 1) & 0x20).Should().Be(0x20);

        for (int i = 0; i < 512; i++) { bus.MemoryController.Ram[(int)Buffer + i] = (byte)(i * 3); }
        StartDma(bus, write: true);
        bus.WriteWord(DmaMode, 0x180);
        bus.WriteWord(DmaData, 0xA0);
        RunUntilInterrupt(bus);
        disk.Track(0, 0)[0].Data.SequenceEqual(
            bus.MemoryController.Ram.Slice((int)Buffer, 512)).Should().BeTrue();
    }

    /// <summary>
    ///  The heads reach the cylinders past 80 that programs format.
    /// </summary>
    [TestMethod]
    public void DrivesReachPastCylinder80()
    {
        byte[] image = new byte[82 * 2 * 10 * 512];
        image[81 * 2 * 10 * 512] = 0x81;
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8001, 0x05);
        bus.FloppyController.Insert(0, StDiskFormat.Read(image));
        SelectDriveA(bus);
        bus.WriteWord(DmaMode, 0x086);
        bus.WriteWord(DmaData, 81);
        bus.WriteWord(DmaMode, 0x080);
        bus.WriteWord(DmaData, 0x13);
        RunUntilInterrupt(bus);
        StartDma(bus, write: false);
        bus.WriteWord(DmaMode, 0x080);
        bus.WriteWord(DmaData, 0x80);
        RunUntilInterrupt(bus);
        bus.MemoryController.Ram[(int)Buffer].Should().Be(0x81);
    }

    /// <summary>
    ///  Changing the direction of the DMA clears its count, and bit 6 of the mode turns it off.
    /// </summary>
    [TestMethod]
    public void DmaModeControls()
    {
        StBus bus = StBoard.Create();
        bus.WriteWord(DmaMode, 0x090);
        bus.WriteWord(DmaData, 4);
        bus.ReadWord(DmaMode).Should().Be(0xFF03);
        bus.WriteWord(DmaMode, 0x190);
        bus.ReadWord(DmaMode).Should().Be(0xFF01);

        bus.FloppyController.Insert(0, StBoard.Disk(StBoard.FormattedImage()));
        SelectDriveA(bus);
        StartDma(bus, write: false);
        bus.WriteWord(DmaMode, 0x0C0);
        bus.WriteWord(DmaData, 0x80);
        RunUntilInterrupt(bus);
        bus.Dma.SectorCount.Should().Be(1, "the DMA was off");
        (bus.ReadWord(DmaData) & 4).Should().Be(4, "so the controller lost its data");
    }

    private static void SelectDriveA(StBus bus)
    {
        SetSoundRegister(bus, 7, 0xC0);
        SetSoundRegister(bus, 14, 0b101);
    }

    private static void SetSoundRegister(StBus bus, int register, int value)
    {
        bus.WriteByte(0xFF_8800, register);
        bus.WriteByte(0xFF_8802, value);
    }

    // Sets the DMA up for the first sector of the track: its address, a toggle of the direction, and a count of 1.
    private static void StartDma(StBus bus, bool write)
    {
        bus.WriteByte(0xFF_860D, (int)(Buffer & 0xFF));
        bus.WriteByte(0xFF_860B, (int)(Buffer >> 8));
        bus.WriteByte(0xFF_8609, 0);
        int direction = write ? 0x100 : 0;
        bus.WriteWord(DmaMode, 0x090 | (direction ^ 0x100));
        bus.WriteWord(DmaMode, 0x090 | direction);
        bus.WriteWord(DmaData, 1);
        bus.WriteWord(DmaMode, 0x084 | direction);
        bus.WriteWord(DmaData, 1);
    }

    private static void RunUntilInterrupt(StBus bus)
    {
        ulong clock = bus.Glue.NextSlot;
        ulong end = clock + (3 * StMachine.ClocksPerSecond);
        do
        {
            clock += 32;
            bus.RunTo(clock);
        }
        while ((bus.Mfp.Inputs & 0x20) != 0 && clock < end);

        clock.Should().BeLessThan(end);
    }
}
