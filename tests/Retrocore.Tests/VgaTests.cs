// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  IBM's VGA card, with the values of its BIOS, against the registers of the <i>Personal System/2 Hardware Interface
///  Technical Reference</i> and what the BIOS expects.
/// </summary>
[TestClass]
public partial class VgaTests
{
    private const uint Graphics = 0xA0000;
    private const uint ColorText = 0xB8000;
    private const uint MonochromeText = 0xB0000;
    private const int EnablePort = 0x46E8;

    // The BIOS's tables: the sequencer's registers from 1, the miscellaneous output register, the CRT controller's, the
    // attribute controller's and the graphics controller's ones. A + marks the text modes of 400 lines.
    private static readonly Dictionary<string, string> s_modes = new()
    {
        ["01+"] = "08030002|67|2D2728902BA0BF1F004F0D0E000000009C8E8F141F96B9A3FF"
            + "|000102030405140738393A3B3C3D3E3F0C000F08|0000000000100E00FF",
        ["03"] = "01030002|63|5F4F50825581BF1F00C70607000000009C8E8F281F96B9A3FF"
            + "|0001020304050607101112131415161708000F00|0000000000100E00FF",
        ["03+"] = "00030002|67|5F4F50825581BF1F004F0D0E000000009C8E8F281F96B9A3FF"
            + "|000102030405140738393A3B3C3D3E3F0C000F08|0000000000100E00FF",
        ["04"] = "09030002|63|2D2728902B80BF1F00C10000000000009C8E8F140096B9A2FF"
            + "|0013151702040607101112131415161701000300|0000000000300F00FF",
        ["06"] = "01010006|63|5F4F50825480BF1F00C10000000000009C8E8F280096B9C2FF"
            + "|0017171717171717171717171717171701000100|0000000000000D00FF",
        ["07+"] = "00030002|66|5F4F50825581BF1F004F0D0E000000009C8E8F280F96B9A3FF"
            + "|000808080808080810181818181818180E000F08|0000000000100A00FF",
        ["0D"] = "090F0006|63|2D2728902B80BF1F00C00000000000009C8E8F140096B9E3FF"
            + "|0001020304050607101112131415161701000F00|000000000000050FFF",
        ["0F"] = "010F0006|A2|5F4F50825480BF1F004000000000000083855D280F63BAE3FF"
            + "|000800001818000000080000001800000B000500|0000000000000505FF",
        ["10"] = "010F0006|A3|5F4F50825480BF1F004000000000000083855D280F63BAE3FF"
            + "|000102030405140738393A3B3C3D3E3F01000F00|000000000000050FFF",
        ["11"] = "010F0006|E3|5F4F508254800B3E0040000000000000EA8CDF2800E704C3FF"
            + "|003F3F3F3F3F3F3F3F3F3F3F3F3F3F3F01000F00|0000000000000501FF",
        ["12"] = "010F0006|E3|5F4F508254800B3E0040000000000000EA8CDF2800E704E3FF"
            + "|000102030405140738393A3B3C3D3E3F01000F00|000000000000050FFF",
        ["13"] = "010F000E|63|5F4F50825480BF1F00410000000000009C8E8F284096B9A3FF"
            + "|000102030405060708090A0B0C0D0E0F41000F00|000000000040050FFF"
    };

    /// <summary>
    ///  Port 46E8h turns the card's memory and its other ports on, and has another address for a card that sees only
    ///  ten bits. The BIOS is there either way.
    /// </summary>
    [TestMethod]
    public void CardIsOffUntilPort46E8()
    {
        byte[] bios = new byte[PcRoms.VgaBiosSize];
        bios[^1] = 0x5A;
        Vga video = new(bios);
        video.WritePort(EnablePort, 0x08);
        SetMode(video, "03+");
        video.AreaAt(ColorText).Should().Be(PcMemoryArea.Video);
        video.HasPort(0x3C0).Should().BeTrue();
        video.HasPort(0x3D4).Should().BeTrue();
        video.HasPort(0x43C0).Should().BeFalse("the card sees the whole address");

        video.WritePort(EnablePort, 0x00);
        video.IsEnabled.Should().BeFalse();
        video.AreaAt(ColorText).Should().Be(PcMemoryArea.Empty);
        video.HasPort(0x3C0).Should().BeFalse();
        video.HasPort(0x3D4).Should().BeFalse();
        video.HasPort(0x2E8).Should().BeFalse();
        video.HasPort(EnablePort).Should().BeTrue();
        video.ReadPort(EnablePort).Should().Be(0xFF);
        video.AreaAt(Vga.BiosAddress).Should().Be(PcMemoryArea.AdapterRom);
        video.ReadMemory(Vga.BiosAddress + 0x5FFF).Should().Be(0x5A);
        video.AreaAt(Vga.BiosAddress + 0x6000).Should().Be(PcMemoryArea.Empty);
    }

    /// <summary>
    ///  Port 102h is there only in setup mode, in which the color table doesn't answer, and its bit 0 turns the card
    ///  off too.
    /// </summary>
    [TestMethod]
    public void SetupModeHasPort102()
    {
        Vga video = new(new byte[PcRoms.VgaBiosSize]);
        video.HasPort(0x102).Should().BeFalse();
        video.WritePort(EnablePort, 0x16);
        video.HasPort(0x102).Should().BeTrue();
        video.HasPort(0x103).Should().BeFalse();
        video.ReadPort(0x102).Should().Be(1);
        video.WritePort(0x102, 0);
        video.WritePort(EnablePort, 0x0E);
        video.IsEnabled.Should().BeFalse();
        video.WritePort(EnablePort, 0x1E);
        video.WritePort(0x102, 1);
        video.IsEnabled.Should().BeTrue();
        video.WritePort(0x3C8, 0x55);
        video.ReadPort(0x3C8).Should().Be(0xFF);
        video.WritePort(EnablePort, 0x0E);
        video.ReadPort(0x3C8).Should().Be(0x00);
        video.WritePort(EnablePort, 0x1E);
        video.WritePort(0x102, 0);
        video.Reset();
        video.IsEnabled.Should().BeFalse();
        video.WritePort(EnablePort, 0x0E);
        video.IsEnabled.Should().BeTrue("the setup port's bit is 1 after a reset");
    }

    /// <summary>
    ///  Every register that a mode sets reads back, at its port for reading.
    /// </summary>
    /// <param name="mode">The mode.</param>
    [TestMethod]
    [DataRow("03+")]
    [DataRow("07+")]
    [DataRow("13")]
    public void RegistersReadBack(string mode)
    {
        Vga video = Create(mode);
        string[] values = s_modes[mode].Split('|');
        int port = mode == "07+" ? 0x3B0 : 0x3D0;
        video.ReadPort(0x3CC).Should().Be(Convert.FromHexString(values[1])[0]);
        ReadAll(0x3C4, 1, 4).Should().Be(values[0]);
        ReadAll(port + 4, 0, 25).Should().Be(values[2]);
        ReadAll(0x3CE, 0, 9).Should().Be(values[4]);

        byte[] attributes = new byte[20];
        video.ReadPort(port + 0xA);
        for (int index = 0; index < attributes.Length; index++)
        {
            video.WritePort(0x3C0, (byte)index);
            video.ReadPort(0x3C0).Should().Be((byte)index);
            attributes[index] = video.ReadPort(0x3C1);
            video.ReadPort(port + 0xA);
        }

        Convert.ToHexString(attributes).Should().Be(values[3]);
        video.WritePort(port + 0xA, 0x02);
        video.ReadPort(0x3CA).Should().Be(0x02);
        video.HasPort(port ^ 0x64).Should().BeFalse("the other monitor's ports aren't the card's");

        string ReadAll(int address, int first, int count)
        {
            byte[] result = new byte[count];
            for (int index = 0; index < count; index++)
            {
                video.WritePort(address, (byte)(first + index));
                video.ReadPort(address).Should().Be((byte)(first + index));
                result[index] = video.ReadPort(address + 1);
            }

            return Convert.ToHexString(result);
        }
    }

    /// <summary>
    ///  Port 3C0h takes an address and its data in turn, and a read of the input status register 1 starts over.
    /// </summary>
    [TestMethod]
    public void AttributePortTakesTurns()
    {
        Vga video = Create("12");
        video.ReadPort(0x3DA);
        video.WritePort(0x3C0, 0x31);
        video.WritePort(0x3C0, 0x12);
        video.WritePort(0x3C0, 0x34);
        video.ReadPort(0x3DA);
        video.WritePort(0x3C0, 0x33);
        video.WritePort(0x3C0, 0x05);
        video.Attributes[0x11].Should().Be(0x12);
        video.Attributes[0x13].Should().Be(0x05);
        video.Attributes[0x14].Should().Be(0x00, "34h was an address whose data didn't come");

        // The palette is the processor's only while bit 5 of the address is off.
        video.WritePort(0x3C0, 0x23);
        video.WritePort(0x3C0, 0x3F);
        video.Attributes[3].Should().Be(0x03);
        video.WritePort(0x3C0, 0x03);
        video.WritePort(0x3C0, 0x3F);
        video.Attributes[3].Should().Be(0x3F);
        video.IsPictureOn.Should().BeFalse();
    }

    /// <summary>
    ///  The color table is at 3C6h to 3C9h, and 3C7h reads whether its address was last written for reading.
    /// </summary>
    [TestMethod]
    public void ColorTableHasItsPorts()
    {
        Vga video = Create("13");
        video.WritePort(0x3C8, 0x20);
        video.ReadPort(0x3C7).Should().Be(0);
        foreach (byte value in new byte[] { 1, 2, 3 }) { video.WritePort(0x3C9, value); }
        video.ReadPort(0x3C8).Should().Be(0x21);
        video.WritePort(0x3C7, 0x20);
        video.ReadPort(0x3C7).Should().Be(3);
        new[] { video.ReadPort(0x3C9), video.ReadPort(0x3C9), video.ReadPort(0x3C9) }.Should().Equal(1, 2, 3);
        video.WritePort(0x3C6, 0x0F);
        video.ReadPort(0x3C6).Should().Be(0x0F);
        video.Dac.PixelMask.Should().Be(0x0F);
    }

    /// <summary>
    ///  The BIOS puts out levels of red, green and blue, and tells the monitors apart by the switch sense bit. These
    ///  are its first ones of each kind.
    /// </summary>
    /// <param name="red">The red level.</param>
    /// <param name="green">The green level.</param>
    /// <param name="blue">The blue level.</param>
    /// <param name="color">The bit that the BIOS wants from a color monitor, if it looks.</param>
    /// <param name="monochrome">The bit that it wants from a monochrome one, if it looks.</param>
    [TestMethod]
    [DataRow(0x12, 0x12, 0x12, 1, 0)]
    [DataRow(0x14, 0x14, 0x14, 1, null)]
    [DataRow(0x2D, 0x14, 0x14, 0, null)]
    [DataRow(0x14, 0x2D, 0x14, 0, null)]
    [DataRow(0x14, 0x14, 0x2D, 0, null)]
    [DataRow(0x04, 0x12, 0x04, null, 1)]
    [DataRow(0x1E, 0x12, 0x04, null, 0)]
    [DataRow(0x04, 0x2D, 0x04, null, 0)]
    [DataRow(0x04, 0x16, 0x15, null, 0)]
    public void SwitchSenseTellsTheMonitor(int red, int green, int blue, int? color, int? monochrome)
    {
        if (color is { } wanted) { Sense(VgaMonitor.Color).Should().Be(wanted); }
        if (monochrome is { } other) { Sense(VgaMonitor.Monochrome).Should().Be(other); }

        int Sense(VgaMonitor monitor)
        {
            Vga video = Create("10", monitor);
            video.WritePort(0x3C8, 0);
            foreach (int value in new[] { red, green, blue }) { video.WritePort(0x3C9, (byte)value); }
            WaitForPicture(video);
            return (video.ReadPort(0x3C2) >> 4) & 1;
        }
    }

    /// <summary>
    ///  A processor's cycle waits for the memory's turn, longest while the picture takes four of the five cycles, and
    ///  shortest with the screen off or outside the picture.
    /// </summary>
    [TestMethod]
    public void ProcessorWaitsForTheMemory()
    {
        Longest(Create("12"), isPicture: true).Should().Be(4);
        Longest(Create("0D"), isPicture: true).Should().Be(2);
        Longest(Create("12"), isPicture: false).Should().Be(2);
        Vga dark = Create("12");
        WriteIndexed(dark, 0x3C4, 1, 0x21);
        Longest(dark, isPicture: true).Should().Be(2);

        static int Longest(Vga video, bool isPicture)
        {
            int longest = 0;
            for (int start = 0; start < 400; start++)
            {
                // From a different place in the memory's cycles each time.
                for (int clock = start % 7; clock >= 0 || video.Crtc.DisplayEnable != isPicture; clock--)
                {
                    video.Clock();
                }

                video.SelectMemory(Graphics, value: null);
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
    ///  Two crystals make the dots: a frame of the modes of 400 lines is a 70th of a second with either, and one of 480
    ///  lines a 60th.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="hertz">The frames in a second.</param>
    [TestMethod]
    [DataRow("03+", 70.09)]
    [DataRow("13", 70.09)]
    [DataRow("01+", 70.09)]
    [DataRow("12", 59.94)]
    public void FramesHaveTheirRates(string mode, double hertz)
    {
        Vga video = Create(mode);
        for (int frame = 0; frame < 3; frame++) { WaitForRetrace(video); }
        double clocks = 0;
        for (int frame = 0; frame < 10; frame++) { clocks += WaitForRetrace(video); }
        double clock = 14_318_180.0 / 3;
        (clock * 10 / clocks).Should().BeApproximately(hertz, 0.01);
        (clock / video.CyclesPerFrame).Should().BeApproximately(hertz, 0.01);
    }

    /// <summary>
    ///  The vertical retrace asks for an interrupt while the CRT controller's register lets it, and holds it until the
    ///  register clears it. The board passes it on as IRQ 2, and whole port addresses to the card.
    /// </summary>
    [TestMethod]
    public void VerticalRetraceInterrupts()
    {
        PcRoms roms = new(new byte[PcRoms.BiosSize], [], [], vgaBios: new byte[0x8000]);
        roms.VgaBios.Length.Should().Be(PcRoms.VgaBiosSize);
        PcMachine machine = new(roms, new() { Adapter = PcAdapter.Vga });
        Vga video = machine.Video.Should().BeOfType<Vga>().Subject;
        machine.Vga.Should().BeSameAs(video);
        WriteBus(0x2E8, 0x08);
        video.IsEnabled.Should().BeFalse();
        WriteBus(EnablePort, 0x08);
        video.IsEnabled.Should().BeTrue();
        SetMode(video, "03+");
        ReadBus(0x3CC).Should().Be(0x67);
        ReadBus(0x43CC).Should().Be(0xFF);

        WriteIndexed(video, 0x3D4, 0x11, 0x0E);
        RunFrame();
        IsRequested().Should().BeFalse();
        WriteIndexed(video, 0x3D4, 0x11, 0x1E);
        IsRequested().Should().BeFalse();
        RunFrame();
        IsRequested().Should().BeTrue();
        (video.ReadPort(0x3C2) & 0x80).Should().Be(0x80);
        WriteIndexed(video, 0x3D4, 0x11, 0x0E);
        IsRequested().Should().BeFalse();
        (video.ReadPort(0x3C2) & 0x80).Should().Be(0);

        void RunFrame()
        {
            for (int clock = 0; clock < video.CyclesPerFrame; clock++) { Idle(); }
        }

        void Idle() =>
            machine.Bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);

        bool IsRequested()
        {
            Idle();
            WriteBus(0x20, 0x0A);
            return (ReadBus(0x20) & 4) != 0;
        }

        void WriteBus(uint port, byte value)
        {
            ISignaledBus<uint, ushort, I8086BusAccess> bus = machine.Bus;
            bus.Write(port, new() { Cycle = I8086BusCycle.IoWrite }, value);
            machine.Bus.Clock(I8086BusState.T4, I8086BusCycle.IoWrite, port, data: 0, isLocked: false);
        }

        byte ReadBus(uint port)
        {
            ISignaledBus<uint, ushort, I8086BusAccess> bus = machine.Bus;
            bus.Read(port, new() { Cycle = I8086BusCycle.IoRead }, out ushort value);
            return (byte)value;
        }
    }

    /// <summary>
    ///  A BIOS of another size isn't one.
    /// </summary>
    [TestMethod]
    public void BiosHasItsSize()
    {
        Action card = static () => _ = new Vga(new byte[0x4000]);
        card.Should().Throw<ArgumentException>();
        Action roms = static () => _ = new PcRoms(new byte[PcRoms.BiosSize], [], [], vgaBios: new byte[0x4000]);
        roms.Should().Throw<ArgumentException>();
        Action machine = static () => _ = new PcMachine(
            new(new byte[PcRoms.BiosSize], [], []),
            new() { Adapter = PcAdapter.Vga });

        machine.Should().Throw<ArgumentException>("the card's BIOS is missing");
    }

    /// <summary>
    ///  Builds a card that is on and in a mode, with a color table that <see cref="Show"/> can read back.
    /// </summary>
    private static Vga Create(string mode, VgaMonitor monitor = VgaMonitor.Color)
    {
        Vga video = new(new byte[PcRoms.VgaBiosSize], monitor);
        video.WritePort(EnablePort, 0x0E);
        SetMode(video, mode);
        video.WritePort(0x3C8, 0);
        for (int color = 0; color < 256; color++)
        {
            video.WritePort(0x3C9, (byte)(color & 0x3F));
            video.WritePort(0x3C9, (byte)(color & 0x3F));
            video.WritePort(0x3C9, (byte)(color >> 6));
        }

        return video;
    }

    /// <summary>
    ///  Sets a mode of IBM's table: its registers, and not its colors or its characters.
    /// </summary>
    /// <param name="video">The adapter, switched on.</param>
    /// <param name="name">The mode, as IBM writes it.</param>
    internal static void SetMode(Vga video, string name)
    {
        byte[][] values = [.. s_modes[name].Split('|').Select(Convert.FromHexString)];
        int port = (values[1][0] & 1) != 0 ? 0x3D0 : 0x3B0;
        WriteIndexed(video, 0x3C4, 0, 1);
        for (int index = 0; index < values[0].Length; index++)
        {
            WriteIndexed(video, 0x3C4, index + 1, values[0][index]);
        }

        video.WritePort(0x3C2, values[1][0]);
        WriteIndexed(video, 0x3C4, 0, 3);
        WriteIndexed(video, port | 4, 0x11, 0);
        for (int index = 0; index < values[2].Length; index++)
        {
            WriteIndexed(video, port | 4, index, values[2][index]);
        }

        for (int index = 0; index < values[3].Length; index++) { WriteAttribute(video, index, values[3][index]); }
        for (int index = 0; index < values[4].Length; index++)
        {
            WriteIndexed(video, 0x3CE, index, values[4][index]);
        }
    }

    private static void WriteIndexed(Vga video, int port, int index, byte value)
    {
        video.WritePort(port, (byte)index);
        video.WritePort(port + 1, value);
    }

    // Writes a register of the attribute controller, and leaves the picture on.
    private static void WriteAttribute(Vga video, int index, byte value)
    {
        video.ReadPort(video.HasPort(0x3DA) ? 0x3DA : 0x3BA);
        video.WritePort(0x3C0, (byte)index);
        video.WritePort(0x3C0, value);
        video.WritePort(0x3C0, 0x20);
    }

    // Runs to the middle of a line of the picture.
    private static void WaitForPicture(Vga video)
    {
        WaitForRetrace(video);
        while (video.Crtc.Line != 100 || video.Crtc.Cell != 20) { video.Clock(); }
    }

    // Runs to the next vertical retrace's start.
    private static int WaitForRetrace(Vga video)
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
