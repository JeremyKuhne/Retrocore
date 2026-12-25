// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The IBM Enhanced Graphics Adapter: its memory, its timing and its picture, with the register values of the BIOS's
///  modes from its manual's tables.
/// </summary>
[TestClass]
public partial class EgaTests
{
    private const uint Graphics = 0xA0000;
    private const uint ColorText = 0xB8000;

    /// <summary>
    ///  The BIOS's modes have the frames that their monitors need: 262 lines of 912 dots of the bus's clock, or 366
    ///  of 744 or 370 of 882 of the adapter's own, or 370 of 784 of the bus's.
    /// </summary>
    /// <param name="name">The mode.</param>
    /// <param name="dots">The dots of a frame.</param>
    /// <param name="hertz">The dots' clock.</param>
    [TestMethod]
    [DataRow("03", 912 * 262, 14_318_182)]
    [DataRow("0D", 912 * 262, 14_318_182)]
    [DataRow("03*", 744 * 366, 16_257_000)]
    [DataRow("07", 882 * 370, 16_257_000)]
    [DataRow("10", 744 * 366, 16_257_000)]
    [DataRow("0F-64K", 784 * 370, 14_318_182)]
    public void ModesHaveTheirMonitorsFrames(string name, int dots, int hertz)
    {
        Ega video = Create(name);
        WaitForRetrace(video);
        int clocks = 0;
        for (int frame = 0; frame < 4; frame++) { clocks += WaitForRetrace(video); }
        double expected = 4.0 * dots / hertz * PcTiming.ClockHertz;
        ((double)clocks).Should().BeApproximately(expected, 6);
    }

    /// <summary>
    ///  A whole frame drawn from within the vertical retrace is in its place, as from anywhere else.
    /// </summary>
    [TestMethod]
    public void AFrameFromTheRetraceIsInItsPlace()
    {
        Ega video = Create("07", EgaMonitor.Monochrome);
        WriteAttribute(video, 0x11, 0x08);
        byte[] expected = Whole();
        expected.Should().Contain(0xAA, "the border is lit");
        WaitForRetrace(video);
        for (int clock = 0; clock < 5 * 260; clock++) { video.Clock(); }
        video.Crtc.VerticalSync.Should().BeTrue();
        Whole().Should().Equal(expected);

        byte[] Whole()
        {
            byte[] pixels = new byte[video.Width * video.Height * 4];
            video.Render(pixels, scanned: false);
            return pixels;
        }
    }

    /// <summary>
    ///  The horizontal retrace is as wide as its registers say, also when its delay takes it past the line's end.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="characters">The characters it takes.</param>
    [TestMethod]
    [DataRow("03*", 10)]
    [DataRow("07", 15)]
    [DataRow("0F-64K", 16)]
    public void HorizontalRetraceHasItsWidth(string mode, int characters)
    {
        EgaCrtc crtc = Create(mode).Crtc;
        int line = crtc.Registers[0] + 2;
        int width = 0;
        for (int i = 0; i < line * 4; i++)
        {
            crtc.Tick();
            if (i >= line && crtc.HorizontalSync) { width++; }
        }

        width.Should().Be(characters * 3);
    }

    /// <summary>
    ///  A frame of the machine's is one of the monitor's.
    /// </summary>
    [TestMethod]
    public void FrameLengthsAreTheMonitors()
    {
        Create("03").CyclesPerFrame.Should().Be(912 * 262 / 3);
        Create("07", EgaMonitor.Monochrome).CyclesPerFrame.Should().Be((int)(882.0 * 370 / 16_257_000 * 52_500_000 / 11));
    }

    /// <summary>
    ///  The clock select chooses the switch that the input status register 0 shows, the first with 3.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="switches">The switches, the first one in bit 0, where 1 is off.</param>
    [TestMethod]
    [DataRow(EgaMonitor.Color, 0b0111)]
    [DataRow(EgaMonitor.Enhanced, 0b1001)]
    [DataRow(EgaMonitor.Monochrome, 0b1011)]
    public void SwitchesNameTheMonitor(EgaMonitor monitor, int switches)
    {
        Ega video = new(new byte[PcRoms.EgaBiosSize], monitor);
        int read = 0;
        for (int select = 0; select < 4; select++)
        {
            video.WritePort(0x3C2, (byte)(select << 2));
            read |= ((video.ReadPort(0x3C2) >> 4) & 1) << (3 - select);
        }

        read.Should().Be(switches);
    }

    /// <summary>
    ///  The chip holds the BIOS backwards, because the adapter inverts its address, and the processor sees it the right
    ///  way round from either kind of dump.
    /// </summary>
    [TestMethod]
    public void BiosReadsForwards()
    {
        byte[] bios = new byte[PcRoms.EgaBiosSize];
        (bios[0], bios[1], bios[2]) = (0x55, 0xAA, 0x20);
        Ega forwards = new(bios);
        Array.Reverse(bios);
        Ega backwards = new(bios);
        foreach (Ega video in new[] { forwards, backwards })
        {
            video.AreaAt(0xC0000).Should().Be(PcMemoryArea.AdapterRom);
            video.AreaAt(0xC3FFF).Should().Be(PcMemoryArea.AdapterRom);
            video.AreaAt(0xC4000).Should().Be(PcMemoryArea.Empty);
            video.ReadMemory(0xC0000).Should().Be(0x55);
            video.PeekMemory(0xC0002).Should().Be(0x20);
        }
    }

    /// <summary>
    ///  The miscellaneous register of the graphics controllers opens one of four windows, and the output register's bit 1
    ///  all of them.
    /// </summary>
    /// <param name="window">The window.</param>
    /// <param name="first">Its first address.</param>
    /// <param name="last">Its last address.</param>
    [TestMethod]
    [DataRow(0, 0xA0000u, 0xBFFFFu)]
    [DataRow(1, 0xA0000u, 0xAFFFFu)]
    [DataRow(2, 0xB0000u, 0xB7FFFu)]
    [DataRow(3, 0xB8000u, 0xBFFFFu)]
    public void WindowsAreTheProcessors(int window, uint first, uint last)
    {
        Ega video = Create("10");
        WriteIndexed(video, 0x3CE, 6, (byte)(1 | (window << 2)));
        video.AreaAt(first).Should().Be(PcMemoryArea.Video);
        video.AreaAt(last).Should().Be(PcMemoryArea.Video);
        video.AreaAt(first - 1).Should().Be(PcMemoryArea.Empty);
        if (last < 0xBFFFF) { video.AreaAt(last + 1).Should().Be(PcMemoryArea.Empty); }

        video.WritePort(0x3C2, 0xA5);
        video.AreaAt(first).Should().Be(PcMemoryArea.Empty);
    }

    /// <summary>
    ///  A write goes through the rotation, the set/reset values, the function with the latches and the bit mask.
    /// </summary>
    /// <param name="mode">The write mode.</param>
    /// <param name="rotate">The data rotate register.</param>
    /// <param name="setReset">The set/reset values.</param>
    /// <param name="enable">The planes that take them.</param>
    /// <param name="bitMask">The bit mask.</param>
    /// <param name="expected">The planes afterwards, plane 3 first, from F0 CC AA 55 in the latches and memory.</param>
    [TestMethod]
    [DataRow(0, 0x00, 0x0, 0x0, 0xFF, 0x81818181u, DisplayName = "The byte")]
    [DataRow(0, 0x01, 0x0, 0x0, 0xFF, 0xC0C0C0C0u, DisplayName = "Rotated to the right")]
    [DataRow(0, 0x01, 0x5, 0x6, 0xFF, 0xC0FF00C0u, DisplayName = "Set and reset")]
    [DataRow(0, 0x08, 0x0, 0x0, 0xFF, 0x80808001u, DisplayName = "And")]
    [DataRow(0, 0x10, 0x0, 0x0, 0xFF, 0xF1CDABD5u, DisplayName = "Or")]
    [DataRow(0, 0x18, 0x0, 0x0, 0xFF, 0x714D2BD4u, DisplayName = "Exclusive or")]
    [DataRow(0, 0x00, 0x0, 0x0, 0x0F, 0xF1C1A151u, DisplayName = "Four bits of the byte")]
    [DataRow(1, 0x18, 0xF, 0xF, 0x00, 0xF0CCAA55u, DisplayName = "The latches")]
    [DataRow(2, 0x00, 0x0, 0x0, 0xFF, 0x000000FFu, DisplayName = "A color")]
    [DataRow(2, 0x18, 0x0, 0x0, 0x3C, 0xF0CCAA69u, DisplayName = "A color exclusive or in four bits")]
    public void WritesGoThroughTheControllers(int mode, int rotate, int setReset, int enable, int bitMask, uint expected)
    {
        Ega video = Create("10");
        WritePlanes(video, 0x1234, 0xF0CCAA55);
        video.ReadMemory(Graphics + 0x1234);
        WriteIndexed(video, 0x3CE, 0, (byte)setReset);
        WriteIndexed(video, 0x3CE, 1, (byte)enable);
        WriteIndexed(video, 0x3CE, 3, (byte)rotate);
        WriteIndexed(video, 0x3CE, 5, (byte)mode);
        WriteIndexed(video, 0x3CE, 8, (byte)bitMask);
        video.WriteMemory(Graphics + 0x1234, 0x81);
        Planes(video, 0x1234).Should().Be(expected);
    }

    /// <summary>
    ///  The map mask picks the planes that a write reaches.
    /// </summary>
    [TestMethod]
    public void MapMaskPicksPlanes()
    {
        Ega video = Create("10");
        WriteIndexed(video, 0x3C4, 2, 0b0101);
        video.WriteMemory(Graphics, 0x3C);
        Planes(video, 0).Should().Be(0x003C003C);
    }

    /// <summary>
    ///  The processor reads a plane, or the pixels that have a color in the planes that count.
    /// </summary>
    [TestMethod]
    public void ReadsGiveAPlaneOrACompare()
    {
        Ega video = Create("10");
        WritePlanes(video, 0, 0xF0CCAA55);
        byte[] planes = new byte[4];
        for (int plane = 0; plane < 4; plane++)
        {
            WriteIndexed(video, 0x3CE, 4, (byte)plane);
            planes[plane] = video.ReadMemory(Graphics);
        }

        planes.Should().Equal(0x55, 0xAA, 0xCC, 0xF0);

        // Bits 5 and 1 of the four planes, in that order, are 1010 and 0010.
        WriteIndexed(video, 0x3CE, 5, 0x08);
        WriteIndexed(video, 0x3CE, 2, 0b1010);
        video.ReadMemory(Graphics).Should().Be(0b0010_0000);
        WriteIndexed(video, 0x3CE, 7, 0b0111);
        video.ReadMemory(Graphics).Should().Be(0b0010_0010);
    }

    /// <summary>
    ///  Even addresses are plane 0's and odd ones plane 1's, and the bit that the choice leaves over comes from address
    ///  bit 14 without the expansion card, and with it from the page bit.
    /// </summary>
    /// <param name="kilobytes">The memory.</param>
    /// <param name="miscellaneous">The miscellaneous output register.</param>
    /// <param name="address">The processor's address.</param>
    /// <param name="plane">The plane.</param>
    /// <param name="cell">The address in it.</param>
    [TestMethod]
    [DataRow(256, 0x23, 0xB8002u, 0, 0x0002)]
    [DataRow(256, 0x23, 0xB8003u, 1, 0x0002)]
    [DataRow(256, 0x03, 0xB8003u, 1, 0x0003)]
    [DataRow(256, 0x23, 0xBC002u, 0, 0x4002)]
    [DataRow(64, 0x23, 0xB8002u, 0, 0x0002)]
    [DataRow(64, 0x23, 0xBC002u, 0, 0x0003)]
    public void TextAddressesChainThePlanes(int kilobytes, int miscellaneous, uint address, int plane, int cell)
    {
        Ega video = Create("03", kilobytes: kilobytes);
        WriteIndexed(video, 0x3C4, 4, (byte)(kilobytes == 64 ? 0x01 : 0x03));
        video.WritePort(0x3C2, (byte)miscellaneous);
        video.WriteMemory(address, 0x5A);
        video.Memory.Peek(plane, cell).Should().Be(0x5A);
        video.ReadMemory(address).Should().Be(0x5A);
    }

    /// <summary>
    ///  The planes read high in the window where there is no memory, by which the BIOS finds its size.
    /// </summary>
    /// <param name="kilobytes">The memory.</param>
    /// <param name="size">A plane's size.</param>
    [TestMethod]
    [DataRow(64, 0x4000)]
    [DataRow(128, 0x8000)]
    [DataRow(256, 0x10000)]
    public void PlanesAreAQuarterOfTheMemory(int kilobytes, int size)
    {
        Ega video = Create("10", kilobytes: kilobytes);
        video.Memory.PlaneSize.Should().Be(size);
        video.WriteMemory(Graphics, 0xAA);
        video.WriteMemory(Graphics + (uint)size - 1, 0xBB);
        video.PeekMemory(Graphics + (uint)size - 1).Should().Be(0xBB);
        video.AreaAt(Graphics + (uint)size)
            .Should().Be(size < 0x10000 ? PcMemoryArea.Video : PcMemoryArea.Empty);

        if (size < 0x10000)
        {
            video.WriteMemory(Graphics + (uint)size, 0xCC);
            video.PeekMemory(Graphics + (uint)size).Should().Be(0xFF);
        }

        video.PeekMemory(Graphics).Should().Be(0xAA);

        FluentActions.Invoking(() => new Ega(new byte[PcRoms.EgaBiosSize], kilobytes: 192))
            .Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A processor's cycle waits for the memory's turn, longer when the picture takes four of the five cycles.
    /// </summary>
    [TestMethod]
    public void ProcessorWaitsForTheMemory()
    {
        Longest(Create("03")).Should().Be(7);
        Longest(Create("01")).Should().Be(4);

        static int Longest(Ega video)
        {
            int longest = 0;
            for (int start = 0; start < 32; start++)
            {
                for (int clock = 0; clock <= start; clock++) { video.Clock(); }
                video.SelectMemory(ColorText, value: null);
                int clocks = 0;
                while (!video.IsReady)
                {
                    video.Clock();
                    clocks++;
                }

                clocks.Should().BePositive();
                longest = Math.Max(longest, clocks);
            }

            return longest;
        }
    }

    /// <summary>
    ///  The vertical retrace asks for an interrupt while the CRT controller's register lets it, and holds it until the
    ///  register clears it. The board passes it on as IRQ 2.
    /// </summary>
    [TestMethod]
    public void VerticalRetraceInterrupts()
    {
        PcRoms roms = new(new byte[PcRoms.BiosSize], [], [], new byte[PcRoms.EgaBiosSize]);
        PcMachine machine = new(roms, new() { Adapter = PcAdapter.Ega });
        machine.Cga.Should().BeNull();
        Ega video = machine.Video.Should().BeOfType<Ega>().Subject;
        machine.Ega.Should().BeSameAs(video);
        SetMode(video, "03");
        RunFrame();
        IsRequested().Should().BeFalse();

        WriteIndexed(video, 0x3D4, 0x11, 0x04);
        WriteIndexed(video, 0x3D4, 0x11, 0x14);
        IsRequested().Should().BeFalse();
        RunFrame();
        IsRequested().Should().BeTrue();
        (video.ReadPort(0x3C2) & 0x80).Should().Be(0x80);
        WriteIndexed(video, 0x3D4, 0x11, 0x04);
        IsRequested().Should().BeFalse();
        (video.ReadPort(0x3C2) & 0x80).Should().Be(0);

        void RunFrame()
        {
            for (int clock = 0; clock < video.CyclesPerFrame; clock++)
            {
                machine.Bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
            }
        }

        bool IsRequested()
        {
            machine.Bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
            ISignaledBus<uint, ushort, I8086BusAccess> bus = machine.Bus;
            I8086BusAccess write = new() { Cycle = I8086BusCycle.IoWrite };
            bus.Write(0x20, write, 0x0A);
            machine.Bus.Clock(I8086BusState.T4, I8086BusCycle.IoWrite, 0x20, data: 0, isLocked: false);
            bus.Read(0x20, new() { Cycle = I8086BusCycle.IoRead }, out ushort requests);
            return (requests & 4) != 0;
        }
    }

    /// <summary>
    ///  The ports from 3B0h or 3D0h are the adapter's, by the miscellaneous output register's bit 0.
    /// </summary>
    [TestMethod]
    public void PortsMoveWithTheMonitor()
    {
        Ega video = Create("03");
        video.HasPort(0x3D4).Should().BeTrue();
        video.HasPort(0x3B4).Should().BeFalse();
        WriteIndexed(video, 0x3D4, 0x0E, 0x12);
        video.ReadPort(0x3D5).Should().Be(0x12);
        video.WritePort(0x3C2, 0xA6);
        video.HasPort(0x3D4).Should().BeFalse();
        video.HasPort(0x3BA).Should().BeTrue();
        video.ReadPort(0x3B5).Should().Be(0x12);
    }

    /// <summary>
    ///  Builds an adapter in a mode.
    /// </summary>
    private static Ega Create(string mode, EgaMonitor monitor = EgaMonitor.Enhanced, int kilobytes = 256)
    {
        Ega video = new(new byte[PcRoms.EgaBiosSize], monitor, kilobytes);
        SetMode(video, mode);
        return video;
    }

    /// <summary>
    ///  Sets a mode of the BIOS: the sequencer's registers from 1, the miscellaneous output register, the CRT
    ///  controller's, the attribute controller's and the graphics controllers' ones.
    /// </summary>
    /// <param name="video">The adapter.</param>
    /// <param name="name">The mode's name in the table.</param>
    internal static void SetMode(Ega video, string name)
    {
        string[] values = s_modes[name].Split('|');
        byte[] sequencer = Convert.FromHexString(values[0]);
        byte miscellaneous = Convert.FromHexString(values[1])[0];
        byte[] crtc = Convert.FromHexString(values[2]);
        byte[] attributes = Convert.FromHexString(values[3]);
        byte[] graphics = Convert.FromHexString(values[4]);
        int port = (miscellaneous & 1) != 0 ? 0x3D0 : 0x3B0;

        WriteIndexed(video, 0x3C4, 0, 1);
        for (int index = 0; index < sequencer.Length; index++)
        {
            WriteIndexed(video, 0x3C4, index + 1, sequencer[index]);
        }

        video.WritePort(0x3C2, miscellaneous);
        WriteIndexed(video, 0x3C4, 0, 3);
        for (int index = 0; index < crtc.Length; index++)
        {
            WriteIndexed(video, port | 4, index, crtc[index]);
        }

        for (int index = 0; index < attributes.Length; index++) { WriteAttribute(video, index, attributes[index]); }
        for (int index = 0; index < graphics.Length; index++)
        {
            WriteIndexed(video, 0x3CE, index, graphics[index]);
        }

    }

    private static readonly Dictionary<string, string> s_modes = new()
    {
        ["01"] = "0B030003|23|37272D37311504110007060700000000E124C71408E0F0A3FF"
            + "|0001020304050607101112131415161708000F00|0000000000100E00FF",
        ["03"] = "01030003|23|704F5C2F5F0704110007060700000000E124C72808E0F0A3FF"
            + "|0001020304050607101112131415161708000F00|0000000000100E00FF",
        ["03*"] = "01030003|A7|5B4F5337515B6C1F000D0607000000005E2B5D280F5E0AA3FF"
            + "|000102030405140738393A3B3C3D3E3F08000F00|0000000000100E00FF",
        ["04"] = "0B030002|23|37272D37301404110001000000000000E124C71400E0F0A2FF"
            + "|0013151702040607101112131415161701000300|0000000000300F00FF",
        ["06"] = "01010006|23|704F592D5E0604110001000000000000E023C72800DFEFC2FF"
            + "|0017171717171717171717171717171701000100|0000000000000D00FF",
        ["07"] = "00030003|A6|604F563A5160701F000D0B0C000000005E2E5D280D5E6EA3FF"
            + "|000808080808080810181818181818180E000F08|0000000000100A00FF",
        ["0D"] = "0B0F0006|23|37272D37301404110000000000000000E124C71400E0F0E3FF"
            + "|0001020304050607101112131415161701000F00|000000000000050FFF",
        ["0F-64K"] = "050F0000|A2|604F561A50E0701F00000000000000005E2E5D140D5E6E8BFF"
            + "|000800001818000000080000001800000B000500|000000000010070FFF",
        ["10"] = "010F0006|A7|5B4F533752006C1F00000000000000005E2B5D280F5F0AE3FF"
            + "|000102030405140738393A3B3C3D3E3F01000F00|000000000000050FFF"
    };

    private static void WriteIndexed(Ega video, int port, int index, byte value)
    {
        video.WritePort(port, (byte)index);
        video.WritePort(port + 1, value);
    }

    /// <summary>
    ///  Writes a register of the attribute controller, and leaves the picture on.
    /// </summary>
    /// <param name="video">The adapter.</param>
    /// <param name="index">The register.</param>
    /// <param name="value">The value.</param>
    internal static void WriteAttribute(Ega video, int index, byte value)
    {
        video.ReadPort(video.HasPort(0x3DA) ? 0x3DA : 0x3BA);
        video.WritePort(0x3C0, (byte)index);
        video.WritePort(0x3C0, value);
        video.WritePort(0x3C0, 0x20);
    }

    private static void WritePlanes(Ega video, uint address, uint planes)
    {
        for (int plane = 0; plane < 4; plane++)
        {
            WriteIndexed(video, 0x3C4, 2, (byte)(1 << plane));
            video.WriteMemory(Graphics + address, (byte)(planes >> (plane * 8)));
        }

        WriteIndexed(video, 0x3C4, 2, 0x0F);
    }

    private static uint Planes(Ega video, int address)
    {
        uint planes = 0;
        for (int plane = 0; plane < 4; plane++) { planes |= (uint)video.Memory.Peek(plane, address) << (plane * 8); }
        return planes;
    }

    // Runs to the next vertical retrace's start.
    private static int WaitForRetrace(Ega video)
    {
        int clocks = 0;
        while (video.Crtc.VerticalSync) { Clock(); }
        while (!video.Crtc.VerticalSync) { Clock(); }
        return clocks;

        void Clock()
        {
            video.Clock();
            (++clocks).Should().BeLessThan(1_000_000);
        }
    }
}
