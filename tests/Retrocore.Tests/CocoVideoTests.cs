// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  The CoCo 1 and 2's VDG output: text, semigraphics and graphics as BASIC sets them up.
/// </summary>
[TestClass]
public class CocoVideoTests
{
    private const uint Green = 0xFF00D230;
    private const uint DarkGreen = 0xFF007C00;
    private const uint Blue = 0xFFB43A4C;
    private const uint Buff = 0xFFADC8BF;
    private const uint Red = 0xFF36329A;
    private const int BorderX = 32;
    private const int BorderY = 24;

    /// <summary>
    ///  After boot the screen is dark green text on bright green (the VDG's inverse video, which Color BASIC uses for
    ///  normal text), with the black border of the text modes.
    /// </summary>
    [TestMethod]
    public void TextIsGreenOnDarkGreen()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        uint[] frame = Render(machine);

        // Row 0's first cell holds E of EXTENDED: dots in rows 3-9, bright background in rows 0-2.
        Cell(frame, 0, 0).Should().Contain(Green).And.Contain(DarkGreen);
        Pixel(frame, 0, 0).Should().Be(Green);
        Pixel(frame, 2, 3).Should().Be(DarkGreen);
        frame[0].Should().Be(0xFF000000);
        machine.Bus.RequireVideo().IsText.Should().BeTrue();
    }

    /// <summary>
    ///  CLS 3 fills the screen with semigraphics 4 blocks in blue, the third color.
    /// </summary>
    [TestMethod]
    public void ClearScreenFillsSemigraphicsBlocks()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, "cls 3\r");
        uint[] frame = Render(machine);
        Pixel(frame, 128, 150).Should().Be(Blue);
    }

    /// <summary>
    ///  The composite monitor leaves text as a color monitor shows it, and a television gives it fringes. Neither is for
    ///  an RGB monitor or a machine without artifact colors.
    /// </summary>
    /// <param name="model">The machine.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void OnlyTelevisionFringesText(CocoModel model)
    {
        CocoRoms roms = model == CocoModel.Coco3
            ? CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size])
            : CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], extendedBasic: default);

        CocoMachine machine = new(new() { Model = model }, roms);
        CocoBus bus = machine.Bus;
        foreach ((ushort address, byte value) in ((ushort, byte)[])[(0xFF23, 0), (0xFF22, 0xFF), (0xFF23, 4), (0xFF22, 0)])
        {
            bus.Write(address, value);
        }

        if (model == CocoModel.Coco3)
        {
            bus.Write(0xFF90, 0x80);
            for (int entry = 0; entry < 16; entry++) { bus.Write((ushort)(0xFFB0 + entry), (byte)(entry * 4)); }
        }

        for (int index = 0; index < 512; index++)
        {
            bus.Write((ushort)(bus.Sam.DisplayOffset + index), (byte)(index & 0x3F));
        }

        uint[] Shown(CocoMonitor monitor)
        {
            machine.Bus.Monitor = monitor;
            byte[] pixels = new byte[machine.Bus.VideoOutput.Width * machine.Bus.VideoOutput.Height * 4];
            machine.Bus.VideoOutput.Render(pixels, scanned: false);
            return MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
        }

        uint[] plain = Shown(CocoMonitor.Color);
        plain.Distinct().Should().HaveCountGreaterThan(1);
        Shown(CocoMonitor.Composite).Should().Equal(plain);
        Shown(CocoMonitor.Television).Should().NotEqual(plain);

        CocoMachine sharp = new(new() { Model = model, ArtifactColors = CocoArtifactColors.None }, roms);
        Action set = () => sharp.Bus.Monitor = CocoMonitor.Television;
        set.Should().Throw<InvalidOperationException>();
        if (model == CocoModel.Coco3)
        {
            new CocoMachine(new() { Model = model, RgbMonitor = true }, roms).Bus.HasArtifactColors.Should().BeFalse();
        }
    }

    /// <summary>
    ///  Alternate dots of PMODE 4 are solid blue or red by which are lit, and the artifacts option swaps them; a lone dot
    ///  stays buff on the composite monitor.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(CocoMonitor.Composite)]
    [DataRow(CocoMonitor.Television)]
    public void AlternateDotsAreSolidArtifactColors(CocoMonitor monitor)
    {
        foreach (CocoArtifactColors order in (CocoArtifactColors[])[CocoArtifactColors.BlueRed, CocoArtifactColors.RedBlue])
        {
            CocoMachine machine = new(
                new() { Model = CocoModel.Coco2, ArtifactColors = order },
                CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], extendedBasic: default));

            CocoBus bus = machine.Bus;
            bus.Write(0xFF23, 0x00);
            bus.Write(0xFF22, 0xFF);
            bus.Write(0xFF23, 0x04);
            bus.Write(0xFF22, 0xF8);
            foreach (ushort address in (ushort[])[0xFFC3, 0xFFC5]) { bus.Write(address, 0); }
            int start = bus.Sam.DisplayOffset;
            for (int index = 0; index < 32; index++)
            {
                bus.Write((ushort)(start + index), 0xAA);
                bus.Write((ushort)(start + 32 + index), 0x55);
                bus.Write((ushort)(start + 64 + index), index == 16 ? (byte)0x10 : (byte)0);
            }

            bus.Monitor = monitor;
            byte[] pixels = new byte[bus.VideoOutput.Width * bus.VideoOutput.Height * 4];
            bus.VideoOutput.Render(pixels, scanned: false);
            uint[] frame = MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
            uint first = Pixel(frame, 128, 0);
            uint second = Pixel(frame, 128, 1);
            for (int x = 120; x < 136; x++)
            {
                Pixel(frame, x, 0).Should().Be(first);
                Pixel(frame, x, 1).Should().Be(second);
            }

            if (monitor == CocoMonitor.Composite)
            {
                bus.Monitor = CocoMonitor.Color;
                bus.VideoOutput.Render(pixels, scanned: false);
                uint[] plain = MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
                Pixel(plain, 128, 0).Should().Be(first, "Color composite has Color's artifact colors");
                Pixel(plain, 128, 1).Should().Be(second);
            }

            uint blue = order == CocoArtifactColors.BlueRed ? first : second;
            uint red = order == CocoArtifactColors.BlueRed ? second : first;
            ((blue >> 16) & 0xFF).Should().BeGreaterThan((blue & 0xFF) + 80);
            (red & 0xFF).Should().BeGreaterThan(((red >> 16) & 0xFF) + 80);
            if (monitor == CocoMonitor.Composite) { Pixel(frame, 131, 2).Should().Be(0xFFADC8BF); }
        }
    }

    /// <summary>
    ///  PMODE 4 shows two-color 256 x 192 graphics: buff on black with color set 1, and a buff border.
    /// </summary>
    [TestMethod]
    public void HighResolutionGraphicsShowsBuff()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, "10 pmode 4,1:pcls:screen 1,1:line(0,0)-(127,191),pset,bf\r20 goto 20\rrun\r");

        // BASIC fills the box a byte at a time at 0.89 MHz.
        machine.Run(5 * (ulong)CocoTiming.ClockHertz);
        uint[] frame = Render(machine);
        machine.Bus.RequireVideo().IsText.Should().BeFalse(CocoMachineTests.Screen(machine));
        Pixel(frame, 10, 100).Should().Be(Buff);
        Pixel(frame, 200, 100).Should().NotBe(Buff);
        frame[0].Should().Be(Buff);
    }

    /// <summary>
    ///  In PMODE 4 with color set 1, alternating dots show as an artifact color, red or blue by the phase.
    /// </summary>
    [TestMethod]
    public void HighResolutionGraphicsShowsArtifactColors()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, "10 pmode 4,1:pcls:screen 1,1\r20 goto 20\rrun\r");
        int start = machine.Bus.Sam.DisplayOffset;
        machine.Bus.Ram.Slice(start, 32).Fill(0xAA);
        machine.Bus.Ram.Slice(start + 32, 32).Fill(0x55);
        uint[] frame = Render(machine, scanned: false);
        Pixel(frame, 0, 0).Should().Be(0xFFF05C26);
        Pixel(frame, 1, 0).Should().Be(0xFFF05C26);
        Pixel(frame, 0, 1).Should().Be(0xFF166AE6);
    }

    /// <summary>
    ///  PMODE 3 shows four-color graphics: PCLS 4 fills with red, color set 0's fourth color.
    /// </summary>
    [TestMethod]
    public void ColorGraphicsShowsTheColorSet()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, "10 pmode 3,1:pcls 4:screen 1,0\r20 goto 20\rrun\r");
        uint[] frame = Render(machine);
        Pixel(frame, 100, 100).Should().Be(Red);
        frame[0].Should().Be(Green);
    }

    /// <summary>
    ///  The MC6847T1 shows codes 0-31 as lowercase when GM0 is set, as Color BASIC 1.3 selects.
    /// </summary>
    [TestMethod]
    public void TheT1ShowsLowercase()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 13, 11, 64);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);

        // Put a (code 1, not inverse) in the top-left cell with GM0 set, then compare with A.
        machine.Bus.Ram[0x0400] = 0x01;
        machine.Bus.Pia1.Write(3, (byte)(machine.Bus.Pia1.ControlB & ~0x04));
        machine.Bus.Pia1.Write(2, 0xF8);
        machine.Bus.Pia1.Write(3, (byte)(machine.Bus.Pia1.ControlB | 0x04));
        machine.Bus.Pia1.Write(2, 0x10);
        uint[] lowercase = Render(machine, scanned: false);
        machine.Bus.Pia1.Write(2, 0x00);
        uint[] uppercase = Render(machine, scanned: false);
        Cell(lowercase, 0, 0).Should().NotEqual(Cell(uppercase, 0, 0));
    }

    private static uint[] Render(CocoMachine machine, bool scanned = true)
    {
        CocoVideo video = machine.Bus.RequireVideo();
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned);
        return MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
    }

    private static uint Pixel(uint[] frame, int x, int y) => frame[((y + BorderY) * 320) + x + BorderX];

    private static uint[] Cell(uint[] frame, int column, int row) =>
        [.. Enumerable.Range(0, 12 * 8).Select(index => Pixel(frame, (column * 8) + (index % 8), (row * 12) + (index / 8)))];
}
