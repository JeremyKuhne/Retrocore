// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Macintosh;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The board the Macintosh 128K and 512K share: its decoding, its cycles' lengths and its chips' wiring, from the
///  sources <see cref="MacBus"/> gives.
/// </summary>
[TestClass]
public class MacBusTests
{
    private const uint ViaBase = 0xEF_E1FE;
    private const uint ViaPortB = ViaBase;
    private const uint ViaPortBDirection = ViaBase + (2 << 9);
    private const uint ViaPortADirection = ViaBase + (3 << 9);
    private const uint ViaInterruptFlags = ViaBase + (13 << 9);
    private const uint ViaInterruptEnable = ViaBase + (14 << 9);
    private const uint ViaPortA = ViaBase + (15 << 9);
    private const uint SccReadControlB = 0x9F_FFF8;
    private const uint SccReadControlA = 0x9F_FFFA;
    private const uint SccWriteControlB = 0xBF_FFF9;
    private const uint SccWriteControlA = 0xBF_FFFB;

    private static readonly M68000BusAccess s_word =
        new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);

    /// <summary>
    ///  At reset the ROM is at 0 and memory at <c>$600000</c>; clearing the VIA's PA4 puts memory at 0, and the ROM is
    ///  at <c>$400000</c> either way.
    /// </summary>
    [TestMethod]
    public void OverlayPutsTheRomAtZero()
    {
        MacBus bus = new(MacModel.Mac128K, PatternRom());
        bus.IsOverlaid.Should().BeTrue();
        bus.Area(0).Should().Be(MacMemoryArea.Rom);
        bus.Area(0x40_0000).Should().Be(MacMemoryArea.Rom);
        bus.Area(0x60_0000).Should().Be(MacMemoryArea.Ram);

        WriteWord(bus, 0x60_0000, 0x1234);
        ReadWord(bus, 0).Should().Be(0x0001, "the ROM");

        WriteByte(bus, ViaPortADirection, 0x10);
        WriteByte(bus, ViaPortA, 0x00);
        bus.IsOverlaid.Should().BeFalse();
        ReadWord(bus, 0).Should().Be(0x1234);
        bus.Area(0x40_0000).Should().Be(MacMemoryArea.Rom);
        bus.Area(0x60_0000).Should().Be(MacMemoryArea.Rom);
        ReadWord(bus, 0x40_0002).Should().Be(0x0203);

        bus.Reset();
        bus.IsOverlaid.Should().BeTrue("the VIA's port A is an input again");
    }

    /// <summary>
    ///  Each part's block with the overlay off, at its ends.
    /// </summary>
    /// <param name="first">The first address.</param>
    /// <param name="last">The last address.</param>
    /// <param name="area">What answers both.</param>
    [TestMethod]
    [DataRow(0x00_0000u, 0x3F_FFFFu, MacMemoryArea.Ram)]
    [DataRow(0x40_0000u, 0x4F_FFFFu, MacMemoryArea.Rom)]
    [DataRow(0x50_0000u, 0x5F_FFFFu, MacMemoryArea.None)]
    [DataRow(0x60_0000u, 0x6F_FFFFu, MacMemoryArea.Rom)]
    [DataRow(0x70_0000u, 0x7F_FFFFu, MacMemoryArea.None)]
    [DataRow(0x80_0000u, 0xBF_FFFFu, MacMemoryArea.Scc)]
    [DataRow(0xC0_0000u, 0xDF_FFFFu, MacMemoryArea.Iwm)]
    [DataRow(0xE0_0000u, 0xEF_FFFFu, MacMemoryArea.Via)]
    [DataRow(0xF0_0000u, 0xF7_FFFFu, MacMemoryArea.Phase)]
    [DataRow(0xF8_0000u, 0xFF_FFFFu, MacMemoryArea.None)]
    public void Decoding(uint first, uint last, MacMemoryArea area)
    {
        MacBus bus = WithoutOverlay();
        bus.Area(first).Should().Be(area);
        bus.Area(last).Should().Be(area);
        bus.Area(first | 0xFF00_0000).Should().Be(area, "the 68000 has 24 address lines");
    }

    /// <summary>
    ///  Memory repeats through its 4 MB, every 128K or 512K, and the ROM every 64K.
    /// </summary>
    /// <param name="is512K">Whether it is the 512K.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void MemoryAndRomRepeat(bool is512K)
    {
        MacModel model = is512K ? MacModel.Mac512K : MacModel.Mac128K;
        MacBus bus = WithoutOverlay(model);
        WriteWord(bus, 0x10, 0xBEEF);
        ReadWord(bus, 0x10 + (uint)model.RamSize).Should().Be(0xBEEF);
        ReadWord(bus, 0x10 + ((uint)model.RamSize / 2)).Should().Be(0);
        ReadWord(bus, 0x40_0000u - (uint)model.RamSize + 0x10).Should().Be(0xBEEF);
        ReadWord(bus, 0x41_0002).Should().Be(ReadWord(bus, 0x40_0002));
    }

    /// <summary>
    ///  Every address below <c>$E00000</c> ends its cycle with DTACK, and every one from there, and an interrupt
    ///  acknowledge, with VPA; none is a bus error.
    /// </summary>
    [TestMethod]
    public void EveryCycleIsAnswered()
    {
        MacBus bus = WithoutOverlay();
        for (uint address = 0; address < 0x100_0000; address += 0x8_0000)
        {
            BusEnding expected = address < 0xE0_0000 ? BusEnding.Acknowledged : BusEnding.Peripheral;
            bus.Read(address, s_word, out _).Ending.Should().Be(expected, $"a read of ${address:X6}");
            bus.Write(address, s_word, 0).Ending.Should().Be(expected, $"a write of ${address:X6}");
        }

        M68000BusAccess acknowledge = new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);
        bus.Read(0xFFFF_FFF3, acknowledge, out _).Ending.Should().Be(BusEnding.Peripheral);
        bus.LastOperation.Should().Be(BusOperation.InterruptAcknowledge);
    }

    /// <summary>
    ///  A cycle's clocks beyond four by the clock of a visible line it starts at: the ROM's ends with a four-clock
    ///  slot of any kind, memory's with one the screen and the sound don't have, and the serial controller's with
    ///  every other slot, at least five clocks on.
    /// </summary>
    /// <param name="clock">The clock of the line.</param>
    /// <param name="ram">Memory's wait.</param>
    /// <param name="rom">The ROM's wait, and the disk controller's and an undecoded address's.</param>
    /// <param name="scc">The serial controller's wait.</param>
    [TestMethod]
    [DataRow(0, 4, 0, 4)]
    [DataRow(1, 3, 3, 3)]
    [DataRow(3, 1, 1, 1)]
    [DataRow(4, 0, 0, 8)]
    [DataRow(5, 7, 3, 7)]
    [DataRow(8, 4, 0, 4)]
    [DataRow(12, 0, 0, 8)]
    [DataRow(253, 7, 3, 7)]
    [DataRow(256, 4, 0, 4)]
    [DataRow(260, 0, 0, 8)]
    [DataRow(264, 0, 0, 4)]
    [DataRow(348, 0, 0, 8)]
    [DataRow(349, 7, 3, 7)]
    public void CyclesWaitForTheirSlots(int clock, int ram, int rom, int scc)
    {
        MacBus bus = WithoutOverlay();
        bus.RunTo((ulong)((100 * MacVideo.ClocksPerLine) + clock));
        Wait(bus, 0x00_0000).Should().Be(ram);
        Wait(bus, 0x40_0000).Should().Be(rom);
        Wait(bus, 0x50_0000).Should().Be(rom);
        Wait(bus, 0xDF_E1FF).Should().Be(rom);
        Wait(bus, SccWriteControlB - 1).Should().Be(scc);
    }

    /// <summary>
    ///  A VPA cycle, the VIA's, the phase bit's or an interrupt acknowledge's, ends with a fall of E at least ten
    ///  clocks on: 10 clocks at best and 19 at worst (the 68000's manual, figures B-4 and B-5).
    /// </summary>
    /// <param name="clock">The clock it starts at.</param>
    /// <param name="length">Its clocks.</param>
    [TestMethod]
    [DataRow(1000, 10)]
    [DataRow(1001, 19)]
    [DataRow(1004, 16)]
    [DataRow(1009, 11)]
    public void PeripheralCyclesWaitForE(int clock, int length)
    {
        MacBus bus = WithoutOverlay();
        bus.RunTo((ulong)clock);
        (4 + Wait(bus, ViaPortB)).Should().Be(length);
        (4 + Wait(bus, 0xF8_0000)).Should().Be(length);
        (4 + bus.Read(0xF0_0000, s_word, out _).WaitClocks).Should().Be(length);
        M68000BusAccess acknowledge = new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);
        (4 + bus.Read(0xFFFF_FFF3, acknowledge, out _).WaitClocks).Should().Be(length);
    }

    /// <summary>
    ///  The VIA gives what it has in the E cycle a read ends with: the timer read a clock after a fall of E is one
    ///  count further than one read at that fall.
    /// </summary>
    [TestMethod]
    public void ViaIsReadInTheLastCycleOfE()
    {
        ReadTimerAt(2000).Should().Be((byte)(ReadTimerAt(2001) + 1));
        ReadTimerAt(2009).Should().Be(ReadTimerAt(2001));
        ReadTimerAt(2010).Should().Be(ReadTimerAt(2001));

        static byte ReadTimerAt(ulong clock)
        {
            MacBus bus = WithoutOverlay();
            WriteByte(bus, ViaBase + (4 << 9), 0xFF);
            WriteByte(bus, ViaBase + (5 << 9), 0xFF);
            bus.RunTo(clock);
            return ReadByte(bus, ViaBase + (4 << 9));
        }
    }

    /// <summary>
    ///  On a blank line only the sound's word, at its start, holds memory up.
    /// </summary>
    [TestMethod]
    public void OnlyTheSoundHoldsUpABlankLine()
    {
        var video = new MacVideo(new byte[0x2_0000]);
        for (int line = 0; line < MacVideo.LinesPerFrame; line++)
        {
            int total = 0;
            for (int clock = 0; clock < MacVideo.ClocksPerLine; clock += MacVideo.SlotClocks)
            {
                total += video.MemoryWait((ulong)((line * MacVideo.ClocksPerLine) + clock));
            }

            total.Should().Be(line < MacVideo.BlankLines ? 4 : 4 * 33, $"line {line}");
        }

        video.MemoryWait(MacVideo.ClocksPerFrame - 1).Should().Be(5, "the next frame's first slot is the sound's");
    }

    /// <summary>
    ///  Bytes go to and come from the half of the bus their strobe is for.
    /// </summary>
    [TestMethod]
    public void BytesUseTheirHalfOfTheBus()
    {
        MacBus bus = WithoutOverlay();
        WriteWord(bus, 0x100, 0x1122);
        WriteByte(bus, 0x100, 0x33);
        ReadWord(bus, 0x100).Should().Be(0x3322);
        WriteByte(bus, 0x101, 0x44);
        ReadWord(bus, 0x100).Should().Be(0x3344);
        bus.Peek(0x100).Should().Be(0x33);
        bus.Peek(0x101).Should().Be(0x44);
        bus.TryPoke(0x101, 0x55).Should().BeTrue();
        ReadWord(bus, 0x100).Should().Be(0x3355);
        bus.TryPoke(0x40_0000, 0x55).Should().BeFalse();
    }

    /// <summary>
    ///  The serial controller's channel is A1 and its data port A2, read from <c>$800000</c> and written from
    ///  <c>$A00000</c>.
    /// </summary>
    [TestMethod]
    public void SccChannelsByAddress()
    {
        MacBus bus = WithoutOverlay();
        WriteByte(bus, SccWriteControlA, 12);
        WriteByte(bus, SccWriteControlA, 0x5A);
        WriteByte(bus, SccWriteControlB, 12);
        WriteByte(bus, SccWriteControlB, 0xA5);
        bus.Scc.WriteRegister(channelB: false, 12).Should().Be(0x5A);
        bus.Scc.WriteRegister(channelB: true, 12).Should().Be(0xA5);
        WriteByte(bus, SccWriteControlA, 12);
        ReadByte(bus, SccReadControlA).Should().Be(0x5A);
        ReadByte(bus, SccReadControlB).Should().Be(0x4C, "channel B's pointer is its own");
    }

    /// <summary>
    ///  A word access in the serial controller's read half asserts its read and write strobes together, which resets
    ///  it.
    /// </summary>
    [TestMethod]
    public void WordReadResetsTheScc()
    {
        MacBus bus = WithoutOverlay();
        WriteByte(bus, SccWriteControlB, 9);
        WriteByte(bus, SccWriteControlB, 0x02);
        bus.Scc.MasterInterruptControl.Should().Be(0x02);
        ReadByte(bus, SccReadControlB);
        bus.Scc.MasterInterruptControl.Should().Be(0x02, "a byte read has no write strobe");
        ReadWord(bus, SccReadControlB);
        bus.Scc.MasterInterruptControl.Should().Be(0xC2, "a reset keeps the low two bits");
    }

    /// <summary>
    ///  The clock phase bit, D0 while A19 is low, reads 0: in phase.
    /// </summary>
    [TestMethod]
    public void PhaseReadsInPhase()
    {
        MacBus bus = WithoutOverlay();
        (ReadWord(bus, 0xF0_0000) & 1).Should().Be(0);
        (ReadWord(bus, 0xF8_0000) & 1).Should().Be(1, "nothing drives it");
        bus.Peek(0xF0_0001).Should().Be(0xFE);
    }

    /// <summary>
    ///  Vertical sync's fall, at the start of each frame, sets the VIA's CA1 flag, which interrupts at level 1 when
    ///  enabled; the serial controller's request takes its place at level 2, and the interrupt switch adds 4.
    /// </summary>
    [TestMethod]
    public void InterruptLevels()
    {
        MacBus bus = WithoutOverlay();
        WriteByte(bus, ViaInterruptEnable, 0x82);
        bus.RunTo(MacVideo.ClocksPerFrame);
        WriteByte(bus, ViaInterruptFlags, 0x7F);
        bus.InterruptLevel.Should().Be(0);
        bus.RunTo(MacVideo.ClocksPerFrame + MacVideo.VerticalSyncStart - 1);
        bus.InterruptLevel.Should().Be(0);
        bus.RunTo(MacVideo.ClocksPerFrame + MacVideo.VerticalSyncStart);
        bus.InterruptLevel.Should().Be(1);

        // An interrupt on a change of channel A's DCD.
        foreach (byte value in (ReadOnlySpan<byte>)[15, 0x08, 1, 0x01, 9, 0x08])
        {
            WriteByte(bus, SccWriteControlA, value);
        }

        bus.Scc.SetModemInputs(channelB: false, carrierDetect: false, clearToSend: false);
        bus.InterruptLevel.Should().Be(2);
        bus.InterruptSwitch = true;
        bus.InterruptLevel.Should().Be(6);
        WriteByte(bus, SccWriteControlA, 0x10);
        bus.InterruptLevel.Should().Be(5);
        WriteByte(bus, ViaInterruptFlags, 0x02);
        bus.InterruptLevel.Should().Be(4);
    }

    /// <summary>
    ///  The VIA counts at a tenth of the 68000's clock.
    /// </summary>
    [TestMethod]
    public void ViaCountsTheEClock()
    {
        MacBus bus = WithoutOverlay();
        WriteByte(bus, ViaBase + (4 << 9), 0xFF);
        WriteByte(bus, ViaBase + (5 << 9), 0xFF);
        bus.RunTo(1_000);
        int before = bus.Peek(ViaBase + (4 << 9)) | (bus.Peek(ViaBase + (5 << 9)) << 8);
        bus.RunTo(11_000);
        int after = bus.Peek(ViaBase + (4 << 9)) | (bus.Peek(ViaBase + (5 << 9)) << 8);
        (before - after).Should().Be(1000);
    }

    /// <summary>
    ///  The clock on the VIA's port B: a bit in as its clock line rises and one out as it falls, the seconds counted
    ///  once a second with the VIA's CA2 falling as each is, and 20 bytes of RAM.
    /// </summary>
    [TestMethod]
    public void RealTimeClockOnPortB()
    {
        MacBus bus = WithoutOverlay();
        WriteByte(bus, ViaPortBDirection, 0x07);
        bus.RealTimeClock.Ram.Length.Should().Be(20);
        bus.RealTimeClock.Seconds = 0xFF;
        bus.RunTo(MacintoshMachine.ClocksPerSecond - 1);
        bus.RealTimeClock.Seconds.Should().Be(0xFF);
        WriteByte(bus, ViaInterruptFlags, 0x01);
        bus.RunTo(MacintoshMachine.ClocksPerSecond);
        bus.RealTimeClock.Seconds.Should().Be(0x100);
        (bus.Peek(ViaInterruptFlags) & 0x01).Should().Be(1, "the one-second interrupt");
        ReadClock(bus, 0x81).Should().Be(0x00);
        ReadClock(bus, 0x85).Should().Be(0x01);

        bus.RunTo(5 * MacintoshMachine.ClocksPerSecond);
        bus.RealTimeClock.Seconds.Should().Be(0x104, "one call counts every second it passes");

        bus.RealTimeClock.Ram[0x12] = 0x9A;
        ReadClock(bus, 0xA9).Should().Be(0x9A);
        (ReadByte(bus, ViaPortB) & 1).Should().Be(1, "the disabled clock no longer drives the last bit, a 0");
    }

    /// <summary>
    ///  The mouse's button pulls the VIA's PB3 low, its quadrature lines are PB4 and PB5, and its interrupt lines the
    ///  serial controller's DCD pins, which read inverted.
    /// </summary>
    [TestMethod]
    public void MouseLines()
    {
        MacBus bus = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
        (ReadByte(bus, ViaPortB) & 0x38).Should().Be(0x08);
        (ReadByte(bus, SccReadControlA) & 0x08).Should().Be(0x08);
        (ReadByte(bus, SccReadControlB) & 0x08).Should().Be(0x08);

        bus.Mouse.ButtonPressed = true;
        bus.Mouse.Move(1, 0);
        for (ulong clock = 0; clock < 2 * MacMouse.StepClocks; clock += 10) { bus.RunTo(clock); }
        (ReadByte(bus, ViaPortB) & 0x38).Should().Be(0x10);
        (ReadByte(bus, SccReadControlA) & 0x08).Should().Be(0);
        (ReadByte(bus, SccReadControlB) & 0x08).Should().Be(0x08);

        bus.Mouse.Move(0, -1);
        for (int i = 0; i < 2000; i++) { bus.RunTo((2 * MacMouse.StepClocks) + (ulong)(i * 10)); }
        (ReadByte(bus, ViaPortB) & 0x38).Should().Be(0x30);
        (ReadByte(bus, SccReadControlB) & 0x08).Should().Be(0);
    }

    /// <summary>
    ///  The VIA's PB6 reads 1 while the beam is in horizontal blanking, and 0 on the 256 clocks a line shows.
    /// </summary>
    [TestMethod]
    public void HorizontalBlankingOnPortB()
    {
        MacBus bus = WithoutOverlay();
        ulong line = 50 * MacVideo.ClocksPerLine;
        int shows = 0;
        for (ulong clock = 0; clock < MacVideo.ClocksPerLine; clock++)
        {
            bus.RunTo(line + clock);
            if ((ReadByte(bus, ViaPortB) & 0x40) == 0) { shows++; }
        }

        shows.Should().Be(256);
    }

    // Reads a register of the clock as the ROM does: the command's bits out, then the data's in, high bit first.
    private static byte ReadClock(MacBus bus, byte command)
    {
        WriteByte(bus, ViaPortBDirection, 0x07);
        WriteByte(bus, ViaPortB, 0x00);
        for (int bit = 7; bit >= 0; bit--)
        {
            byte data = (byte)((command >> bit) & 1);
            WriteByte(bus, ViaPortB, data);
            WriteByte(bus, ViaPortB, (byte)(data | 0x02));
        }

        WriteByte(bus, ViaPortBDirection, 0x06);
        int value = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            WriteByte(bus, ViaPortB, 0x00);
            WriteByte(bus, ViaPortB, 0x02);
            value = (value << 1) | (ReadByte(bus, ViaPortB) & 1);
        }

        WriteByte(bus, ViaPortB, 0x06);
        return (byte)value;
    }

    /// <summary>
    ///  Makes a board with a ROM of a pattern, and turns its overlay off.
    /// </summary>
    /// <param name="model">The model, or null for the 128K.</param>
    /// <returns>The board.</returns>
    internal static MacBus WithoutOverlay(MacModel? model = null)
    {
        model ??= MacModel.Mac128K;
        MacBus bus = new(model, PatternRom(model.RomSize));
        WriteByte(bus, ViaPortADirection, 0x10);
        WriteByte(bus, ViaPortA, 0x00);
        bus.IsOverlaid.Should().BeFalse();
        return bus;
    }

    private static byte[] PatternRom(int size = 0x1_0000)
    {
        byte[] rom = new byte[size];
        for (int i = 0; i < rom.Length; i++) { rom[i] = (byte)i; }
        return rom;
    }

    private static int Wait(MacBus bus, uint address) => bus.Write(address, s_word, 0).WaitClocks;

    private static ushort ReadWord(MacBus bus, uint address)
    {
        bus.Read(address, s_word, out ushort value);
        return value;
    }

    private static void WriteWord(MacBus bus, uint address, ushort value) => bus.Write(address, s_word, value);

    /// <summary>
    ///  Reads a byte, from its half of the bus.
    /// </summary>
    /// <param name="bus">The bus.</param>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal static byte ReadByte(MacBus bus, uint address)
    {
        bus.Read(address & ~1u, M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address), out ushort value);
        return (byte)((address & 1) == 0 ? value >> 8 : value);
    }

    /// <summary>
    ///  Writes a byte, which the 68000 drives on both halves of the bus.
    /// </summary>
    /// <param name="bus">The bus.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal static void WriteByte(MacBus bus, uint address, byte value) => bus.Write(
        address & ~1u,
        M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address),
        (ushort)(value * 0x101));

    /// <summary>
    ///  Assembles a 64K ROM.
    /// </summary>
    /// <param name="source">The source, from the reset vector at 0.</param>
    /// <returns>The ROM.</returns>
    internal static byte[] Rom(string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source),
            new AssemblyOptions(M68000Isa.Name, 0, MacModel.Mac128K.RomSize));

        result.Diagnostics.Should().BeEmpty();
        byte[] rom = new byte[MacModel.Mac128K.RomSize];
        result.Sections[0].Bytes.Span.CopyTo(rom);
        return rom;
    }
}
