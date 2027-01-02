// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Machines;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's composite output on a color television, by the numbers of <c>docs/AppleIIgsHardware.md</c>.
/// </summary>
[TestClass]
public class Apple2gsTelevisionTests
{
    private const int Top = Apple2gsVideo.DisplayTop;
    private const int Middle = Apple2gsVideo.Width / 2;

    // A machine on a television that waits in a loop, with characters whose every line is their code's bits.
    private static Apple2gsMachine Machine()
    {
        byte[] characters = new byte[Apple2gsVideo.CharacterRomSize];
        for (int i = 0; i < characters.Length; i++) { characters[i] = (byte)(i >> 3); }
        byte[] rom = new byte[0x2_0000];
        ReadOnlySpan<byte> program = [0x4C, 0x00, 0xFF];
        program.CopyTo(rom.AsSpan(0x1_FF00));
        rom[0x1_FFFD] = 0xFF;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom, characters: characters);
        machine.Bus.Video.Monitor = Apple2gsMonitor.Television;
        return machine;
    }

    private static void Write(Apple2gsMachine machine, params ReadOnlySpan<(int Address, int Value)> writes)
    {
        foreach ((int address, int value) in writes)
        {
            machine.Bus.Write((uint)address, W65C816BusAccess.Data, (byte)value);
        }
    }

    private static byte[] Render(Apple2gsMachine machine, bool scanned = false)
    {
        byte[] pixels = new byte[Apple2gsVideo.Width * Apple2gsVideo.Height * 4];
        machine.Bus.Video.Render(pixels, scanned);
        return pixels;
    }

    private static (int Red, int Green, int Blue) Pixel(byte[] frame, int x, int line)
    {
        int start = ((line * Apple2gsVideo.Width) + x) * 4;
        return (frame[start], frame[start + 1], frame[start + 2]);
    }

    private static bool IsGray(byte[] frame, int line)
    {
        for (int x = 0; x < Apple2gsVideo.Width; x++)
        {
            (int red, int green, int blue) = Pixel(frame, x, line);
            if (red != green || green != blue) { return false; }
        }

        return true;
    }

    private static void RunToLine(Apple2gsMachine machine, int line)
    {
        while (machine.Bus.Clock.Line == line) { machine.StepCycle(); }
        while (machine.Bus.Clock.Line != line) { machine.StepCycle(); }
    }

    private static void RunAFrame(Apple2gsMachine machine)
    {
        RunToLine(machine, 0);
        RunToLine(machine, 261);
        RunToLine(machine, 0);
    }

    /// <summary>
    ///  A screen of text has no color on the composite output, its background and the border neither, and mixed mode's
    ///  text keeps it, with fringes [1 ch. 4, "Monochrome/Color register"; 3 ch. 2, "Text with color"].
    /// </summary>
    /// <param name="scanned">Whether to draw the scanned frame.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TextIsGrayButInMixedMode(bool scanned)
    {
        Apple2gsMachine machine = Machine();
        machine.Bus.MegaII.Ram[0x0400..0x0800].Fill(0x85);
        Write(machine, (0xC022, 0xF1), (0xC034, 0x06));
        if (scanned) { RunAFrame(machine); }
        byte[] text = Render(machine, scanned);
        Enumerable.Range(0, Apple2gsVideo.Height).Should().OnlyContain(line => IsGray(text, line));

        // White, deep red and medium blue, as grays: the dots are as sharp as on the RGB monitor.
        Pixel(text, Apple2gsVideo.DisplayLeft, Top).Should().Be((255, 255, 255));
        Pixel(text, Apple2gsVideo.DisplayLeft + 2, Top).Red.Should().Be((int)(((0.299 * 0xDD) + (0.114 * 0x33)) + 0.5));
        Pixel(text, 0, 0).Red.Should().Be((int)(((0.299 * 0x22) + (0.587 * 0x22) + (0.114 * 0xFF)) + 0.5));

        // White on black, whose only colors are false ones.
        Write(machine, (0xC022, 0xF0), (0xC034, 0x00), (0xC050, 0), (0xC053, 0));
        if (scanned) { RunAFrame(machine); }
        byte[] mixed = Render(machine, scanned);
        IsGray(mixed, Top + 100).Should().BeFalse("lo-res is in color");
        IsGray(mixed, Top + 170).Should().BeFalse("the text has fringes");
    }

    /// <summary>
    ///  Bit 7 of <c>$C021</c> makes the composite output gray [1 ch. 4, Table 4-13], and leaves the RGB one alone.
    /// </summary>
    /// <param name="newVideo">The New-Video register: Super Hi-Res or not.</param>
    [TestMethod]
    [DataRow(0x01)]
    [DataRow(0xC1)]
    public void TheMonochromeRegisterMakesItGray(int newVideo)
    {
        Apple2gsMachine machine = Machine();
        Span<byte> ram = machine.Bus.MegaII.Ram;
        ram[0x0400..0x0800].Fill(0x66);
        ram[0x1_2000..0x1_9D00].Fill(0x66);
        ram[0x1_9E0C] = 0x2F;
        ram[0x1_9E0D] = 0x02;
        Write(machine, (0xC034, 0x06), (0xC050, 0), (0xC029, newVideo));
        IsGray(Render(machine), Top + 100).Should().BeFalse();

        Write(machine, (0xC021, 0x80));
        byte[] gray = Render(machine);
        Enumerable.Range(0, Apple2gsVideo.Height).Should().OnlyContain(line => IsGray(gray, line));
        machine.Bus.Video.Monitor = Apple2gsMonitor.Rgb;
        Pixel(Render(machine), Middle, Top + 100).Should().Be((0x22, 0x22, 0xFF));
    }

    /// <summary>
    ///  Super Hi-Res is in color while the text switch is on, as it isn't text.
    /// </summary>
    [TestMethod]
    public void SuperHiResIsNotText()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, (0xC034, 0x06), (0xC029, 0xC1));
        IsGray(Render(machine), 0).Should().BeFalse();
        RunAFrame(machine);
        IsGray(Render(machine, scanned: true), 0).Should().BeFalse();
    }

    /// <summary>
    ///  An area of one color is that color, as it is on the RGB monitor.
    /// </summary>
    [TestMethod]
    public void AnAreaKeepsItsColor()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, (0xC050, 0));
        for (int color = 0; color < 16; color++)
        {
            machine.Bus.MegaII.Ram[0x0400..0x0800].Fill((byte)(color * 0x11));
            machine.Bus.Video.Monitor = Apple2gsMonitor.Rgb;
            (int red, int green, int blue) = Pixel(Render(machine), Middle, Top + 50);
            machine.Bus.Video.Monitor = Apple2gsMonitor.Television;
            (int shownRed, int shownGreen, int shownBlue) = Pixel(Render(machine), Middle, Top + 50);
            shownRed.Should().BeCloseTo(red, 1);
            shownGreen.Should().BeCloseTo(green, 1);
            shownBlue.Should().BeCloseTo(blue, 1);
        }
    }

    /// <summary>
    ///  Colors run into their neighbors: two that take turns in Super Hi-Res's narrow pixels are shown as their mean,
    ///  the dithering that gives the mode more colors.
    /// </summary>
    [TestMethod]
    public void NarrowPixelsBlend()
    {
        Apple2gsMachine machine = Machine();
        Span<byte> ram = machine.Bus.MegaII.Ram;

        // Pixels of color 8, 12, 0 and 4: red, blue, red and blue.
        ram[0x1_9E00 + (8 * 2) + 1] = 0x0F;
        ram[0x1_9E00 + (12 * 2)] = 0x0F;
        ram[0x1_9E00 + 1] = 0x0F;
        ram[0x1_9E00 + (4 * 2)] = 0x0F;
        ram[0x1_9D00 + 50] = 0x80;
        Write(machine, (0xC029, 0xC1));
        byte[] frame = Render(machine);
        for (int x = Middle; x < Middle + 8; x++)
        {
            (int red, int green, int blue) = Pixel(frame, x, Top + 50);
            red.Should().BeInRange(0x70, 0x90);
            green.Should().BeLessThan(0x10);
            blue.Should().BeInRange(0x70, 0x90);
        }
    }

    /// <summary>
    ///  Black and white dots as fine as the subcarrier make the hue that the same dots have on the IIe: that of the
    ///  double hi-res color with their pattern, as near as one setting of the set's tint brings all of them. A dot sooner
    ///  or later in the subcarrier's cycle would be 90 degrees off.
    /// </summary>
    /// <param name="pattern">The pattern of four dots, the first in bit 0.</param>
    [TestMethod]
    [DataRow(0b0001)]
    [DataRow(0b0010)]
    [DataRow(0b0100)]
    [DataRow(0b1000)]
    [DataRow(0b0011)]
    [DataRow(0b0110)]
    [DataRow(0b1100)]
    [DataRow(0b1001)]
    public void FineDotsHaveTheHuesOfTheIIes(int pattern)
    {
        Apple2gsMachine machine = Machine();
        Write(machine, (0xC050, 0), (0xC057, 0), (0xC00D, 0), (0xC05E, 0));
        Span<byte> ram = machine.Bus.MegaII.Ram;
        ulong dots = 0x1_1111_1111 * (ulong)pattern;
        for (int column = 0; column < 40; column++)
        {
            int into = column * 14 % 4;
            ram[0x1_2000 + column] = (byte)((dots >> into) & 0x7F);
            ram[0x2000 + column] = (byte)((dots >> (into + 7)) & 0x7F);
        }

        machine.Bus.Video.Monitor = Apple2gsMonitor.Rgb;
        double wanted = Hue(Render(machine));
        Write(machine, (0xC029, 0x21));
        machine.Bus.Video.Monitor = Apple2gsMonitor.Television;
        double shown = Hue(Render(machine));
        Math.Abs(Math.IEEERemainder(shown - wanted, 360)).Should().BeLessThan(60);

        static double Hue(byte[] frame)
        {
            uint pixel = BitConverter.ToUInt32(frame, ((Top * Apple2gsVideo.Width) + Middle) * 4);
            (_, float u, float v) = CompositeDecoder.Components(pixel);
            Math.Sqrt((u * u) + (v * v)).Should().BeGreaterThan(0.1);
            return Math.Atan2(v, u) * 180 / Math.PI;
        }
    }
}
