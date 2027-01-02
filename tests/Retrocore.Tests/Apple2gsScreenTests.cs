// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's Color composite screen, which blends Super Hi-Res's fine stripes, and its choice of hi-res colors.
/// </summary>
[TestClass]
public class Apple2gsScreenTests
{
    private const int Left = (Apple2gsVideo.Width - 640) / 2;
    private const int Top = Apple2gsVideo.DisplayTop;
    private static readonly (int Red, int Green, int Blue) s_white = (255, 255, 255);
    private static readonly (int Red, int Green, int Blue) s_blue = (0, 0, 255);
    private static readonly (int Red, int Green, int Blue) s_mean = (127, 127, 255);

    // A machine with 640 pixels across, whose even pixels are black or blue and odd ones black or white.
    private static Apple2gsMachine Machine()
    {
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, new byte[0x2_0000]);
        Write(machine, 0xE0C029, 0xC1);
        for (int line = 0; line < 200; line++) { Write(machine, 0xE19D00 + line, 0x80); }
        for (int color = 0; color < 16; color++)
        {
            // Two bits choose within four colors that depend on the pixel's place among four.
            int value = (color & 3) != 3 ? 0x000 : (color & 4) != 0 ? 0xFFF : 0x00F;
            Write(machine, 0xE19E00 + (color * 2), value & 0xFF);
            Write(machine, 0xE19E01 + (color * 2), value >> 8);
        }

        return machine;
    }

    private static void Write(Apple2gsMachine machine, int address, int value) =>
        machine.Bus.Write((uint)address, W65C816BusAccess.Data, (byte)value);

    // Fills part of a line with stripes, four pixels to a byte.
    private static void Stripe(Apple2gsMachine machine, int line, int firstByte, int bytes)
    {
        for (int i = 0; i < bytes; i++) { Write(machine, 0xE12000 + (line * 160) + firstByte + i, 0xFF); }
    }

    private static byte[] Render(Apple2gsMachine machine, Apple2gsMonitor monitor)
    {
        machine.Bus.Video.Monitor = monitor;
        byte[] pixels = new byte[Apple2gsVideo.Width * Apple2gsVideo.Height * 4];
        machine.Bus.Video.Render(pixels, scanned: false);
        return pixels;
    }

    private static (int Red, int Green, int Blue) Pixel(byte[] frame, int x, int line)
    {
        int start = ((((Top + line) * Apple2gsVideo.Width) + Left + x) * 4);
        return (frame[start], frame[start + 1], frame[start + 2]);
    }

    /// <summary>
    ///  Stripes that go on for 64 pixels are their mean color from the first to the last, and shorter ones are left.
    /// </summary>
    [TestMethod]
    public void LongStripesAreBlended()
    {
        Apple2gsMachine machine = Machine();
        Stripe(machine, line: 10, firstByte: 20, bytes: 17);
        Stripe(machine, line: 50, firstByte: 20, bytes: 15);
        byte[] rgb = Render(machine, Apple2gsMonitor.Rgb);
        new[] { Pixel(rgb, 80, 10), Pixel(rgb, 81, 10) }.Should().BeEquivalentTo([s_white, s_blue]);

        byte[] blended = Render(machine, Apple2gsMonitor.Blended);
        for (int x = 80; x < 148; x++) { Pixel(blended, x, 10).Should().Be(s_mean, $"{x}"); }
        Pixel(blended, 79, 10).Should().Be((0, 0, 0));
        Pixel(blended, 148, 10).Should().Be((0, 0, 0));
        for (int x = 80; x < 140; x++) { Pixel(blended, x, 50).Should().Be(Pixel(rgb, x, 50), $"{x}"); }
    }

    /// <summary>
    ///  Short stripes are blended where they go on from long ones on the line above or below, as beside an icon.
    /// </summary>
    [TestMethod]
    public void ShortStripesBesideLongOnesAreBlended()
    {
        Apple2gsMachine machine = Machine();
        Stripe(machine, line: 10, firstByte: 20, bytes: 40);
        Stripe(machine, line: 11, firstByte: 20, bytes: 3);
        Stripe(machine, line: 12, firstByte: 20, bytes: 3);
        Stripe(machine, line: 9, firstByte: 50, bytes: 2);
        Stripe(machine, line: 8, firstByte: 90, bytes: 3);
        byte[] blended = Render(machine, Apple2gsMonitor.Blended);
        Pixel(blended, 85, 11).Should().Be(s_mean);
        Pixel(blended, 85, 12).Should().Be(s_mean, "it touches the one above");
        Pixel(blended, 203, 9).Should().Be(s_mean);
        Pixel(blended, 363, 8).Should().NotBe(s_mean, "it touches none");
    }

    /// <summary>
    ///  Narrow stripes are blended where they go on down the picture for more than a line of text, as in a scroll bar.
    /// </summary>
    [TestMethod]
    public void TallStripesAreBlended()
    {
        Apple2gsMachine machine = Machine();
        for (int line = 0; line < 12; line++) { Stripe(machine, 20 + line, firstByte: 20, bytes: 4); }
        for (int line = 0; line < 11; line++) { Stripe(machine, 50 + line, firstByte: 20, bytes: 4); }
        byte[] blended = Render(machine, Apple2gsMonitor.Blended);
        for (int line = 0; line < 12; line++) { Pixel(blended, 85, 20 + line).Should().Be(s_mean, $"{line}"); }
        for (int line = 0; line < 11; line++) { Pixel(blended, 85, 50 + line).Should().NotBe(s_mean, $"{line}"); }
    }

    /// <summary>
    ///  The IIe's modes, text and all, are the RGB monitor's.
    /// </summary>
    [TestMethod]
    public void OtherModesAreLeftAlone()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xE0C029, 0x01);
        Write(machine, 0xE0C050, 0);
        Write(machine, 0xE0C057, 0);
        for (int i = 0; i < 0x2000; i++) { Write(machine, 0xE02000 + i, i * 37); }
        Render(machine, Apple2gsMonitor.Blended).Should().Equal(Render(machine, Apple2gsMonitor.Rgb));
    }

    /// <summary>
    ///  Hi-res has the IIgs's colors, or a IIe's when they are asked for, and lo-res keeps its own.
    /// </summary>
    [TestMethod]
    public void HiresTakesEitherMachinesColors()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xE0C029, 0x01);
        Write(machine, 0xE0C050, 0);
        Write(machine, 0xE0C057, 0);
        for (int i = 0; i < 40; i++) { Write(machine, 0xE02000 + i, i % 2 == 0 ? 0xD5 : 0xAA); }
        int inside = Apple2gsVideo.DisplayLeft - Left + 100;
        Pixel(Render(machine, Apple2gsMonitor.Rgb), inside, 0).Should().Be((34, 34, 255));
        machine.Bus.Video.HasIIeHiresColors = true;
        Pixel(Render(machine, Apple2gsMonitor.Rgb), inside, 0).Should().Be((1, 150, 255));

        Write(machine, 0xE0C056, 0);
        Write(machine, 0xE00400 + 7, 0x66);
        Pixel(Render(machine, Apple2gsMonitor.Rgb), inside, 0).Should().Be((34, 34, 255));
    }

    /// <summary>
    ///  The launch takes whose colors hi-res has, the frame says, and a name that is neither is refused.
    /// </summary>
    [TestMethod]
    public void TheLaunchChoosesTheHiresColors()
    {
        JsonObject configuration = new() { ["machine"] = "apple2gs" };
        IDebugTarget target = OffMachine.Build(configuration);
        using (target as IDisposable)
        {
            ((IHiresColorsTarget)target).HiresColors.Should().Be("iigs");
            target.MainDisplay.State()["hiresColors"]?.GetValue<string>().Should().Be("iigs");
        }

        configuration = new() { ["machine"] = "apple2gs", ["hiresColors"] = "iie" };
        target = OffMachine.Build(configuration);
        using (target as IDisposable)
        {
            target.MainDisplay.State()["hiresColors"]?.GetValue<string>().Should().Be("iie");
        }

        configuration = new() { ["machine"] = "apple2gs", ["hiresColors"] = "iic" };
        Action launch = () => OffMachine.Build(configuration);
        launch.Should().Throw<ArgumentException>().WithMessage("hiresColors must be iigs or iie, not iic.");
    }
}
