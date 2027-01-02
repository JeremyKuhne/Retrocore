// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The Apple II's lines, the PET's, the VIC-II's and the VIC's frames, the 80-column VDC's and the serial terminal's
///  are drawn as they were before they were drawn a cell or a whole pixel at a time: pinned by hashes of
///  pseudo-random pictures from the renderers that worked out each pixel, or wrote each of its bytes, alone. The Apple
///  II's monochrome monitors are pinned as drawn since double lo-res shifts the main memory's dots for them too.
/// </summary>
[TestClass]
public sealed class RenderExactnessTests
{
    private const ulong Offset = 0xCBF2_9CE4_8422_2325;

    /// <summary>
    ///  Lines of random bytes, each column with switches of its own or the whole line with one set, on every monitor,
    ///  with and without the half-dot delay, and with the IIgs's text colors.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="expected">The hash the old renderer gave, or a monochrome monitor's since.</param>
    [TestMethod]
    [DataRow(Apple2Monitor.Color, 3626293255074378552UL)]
    [DataRow(Apple2Monitor.ColorRgb, 8898084935647124212UL)]
    [DataRow(Apple2Monitor.Green, 2599622036878164425UL)]
    [DataRow(Apple2Monitor.Amber, 3946682042266894094UL)]
    [DataRow(Apple2Monitor.White, 9930652025518372181UL)]
    public void Apple2LinesAreUnchanged(Apple2Monitor monitor, ulong expected)
    {
        Random random = new(0x2E);
        byte[] characters = new byte[2048];
        random.NextBytes(characters);
        Apple2LineRenderer renderer = new(characters) { Monitor = monitor };
        byte[] main = new byte[40];
        byte[] auxiliary = new byte[40];
        byte[] colors = new byte[40];
        Apple2Switches[] switches = new Apple2Switches[40];
        bool[] flash = new bool[40];
        byte[] pixels = new byte[Apple2Video.Width * 4];
        ulong hash = Offset;
        for (int step = 0; step < 24_000; step++)
        {
            random.NextBytes(main);
            random.NextBytes(auxiliary);
            random.NextBytes(colors);

            // Sparse bytes too, so lone hi-res dots and dark runs come up as often as dense ones.
            if ((step & 1) != 0)
            {
                for (int column = 0; column < 40; column++) { main[column] &= (byte)random.Next(256); }
            }

            // Whole lines of one mode, lines that change mode once or twice, and lines of a mode a column. An RGB card's
            // own modes, which the old renderer didn't have, are left out.
            const Apple2Switches Modes = Apple2Switches.RgbMode1 | Apple2Switches.RgbMode2;
            Apple2Switches state = (Apple2Switches)random.Next() & ~Modes;
            int change = (step % 3) switch { 0 => 40, 1 => 13, _ => 1 };
            for (int column = 0; column < 40; column++)
            {
                if (column % change == 0) { state = (Apple2Switches)random.Next() & ~Modes; }
                switches[column] = state;
                flash[column] = (random.Next() & 1) != 0;
            }

            renderer.Revision0 = step % 5 == 4;
            random.NextBytes(pixels);
            renderer.Render(pixels, step % 192, main, auxiliary, switches, flash, step % 7 == 6 ? colors : default);
            hash = Mix(hash, pixels);
        }

        hash.Should().Be(expected);
    }

    /// <summary>
    ///  The PET's frames, from memory and as scanned, in both character sets, phosphors and blanked.
    /// </summary>
    [TestMethod]
    public void PetFramesAreUnchanged()
    {
        Random random = new(2001);
        byte[] ram = new byte[1024];
        byte[] characters = new byte[2048];
        random.NextBytes(characters);
        PetVideo video = new(ram, characters);
        byte[] pixels = new byte[video.Width * video.Height * 4];
        ulong hash = Offset;
        for (int step = 0; step < 32; step++)
        {
            for (int line = 0; line < video.Height; line++)
            {
                if ((line & 7) == 0) { random.NextBytes(ram); }
                video.Lowercase = (random.Next() & 1) != 0;
                video.Enabled = (random.Next() & 7) != 0;
                video.StartLine(line);
                video.ShowSnow(line, random.Next(40), (byte)random.Next());
            }

            video.Phosphor = (step & 1) != 0 ? PetPhosphor.Green : PetPhosphor.White;
            video.Render(pixels, scanned: true);
            hash = Mix(hash, pixels);
            video.Render(pixels, scanned: false);
            hash = Mix(hash, pixels);
        }

        hash.Should().Be(3965298338307036113UL);
    }

    /// <summary>
    ///  The VIC-II's frames as scanned and as drawn from memory, through writes to its registers.
    /// </summary>
    [TestMethod]
    public void VicIIFramesAreUnchanged()
    {
        Random random = new(6569);
        VicIITestMemory memory = new();
        random.NextBytes(memory.Bytes);
        random.NextBytes(memory.Colours);
        VicII chip = new(memory, VicIIModel.Mos6569);
        byte[] pixels = new byte[chip.Width * chip.Height * 4];
        ulong hash = Offset;
        chip.Write(0x11, 0x1B);
        chip.Write(0x16, 0xC8);
        chip.Write(0x18, 0x15);
        for (int frame = 0; frame < 12; frame++)
        {
            for (int cycle = 0; cycle < chip.CyclesPerFrame; cycle++)
            {
                // Its colours, scrolling and modes, with the display left on.
                if (cycle % 211 == 0)
                {
                    int register = random.Next(4) == 0 ? 0x16 : random.Next(0x20, 0x2F);
                    chip.Write((ushort)register, (byte)random.Next());
                }

                chip.Tick();
            }

            chip.Render(pixels, scanned: true);
            hash = Mix(hash, pixels);
            chip.Render(pixels, scanned: false);
            hash = Mix(hash, pixels);
        }

        hash.Should().Be(4720180941827104440UL);
    }

    /// <summary>
    ///  The VIC's frames as scanned and as drawn from memory, through writes to its registers, on both chips.
    /// </summary>
    /// <param name="standard">The chip.</param>
    /// <param name="expected">The hash the old renderer gave.</param>
    [TestMethod]
    [DataRow(VicVideoStandard.Ntsc, 5978138512873225803UL)]
    [DataRow(VicVideoStandard.Pal, 11948437452156999870UL)]
    public void VicFramesAreUnchanged(VicVideoStandard standard, ulong expected)
    {
        Random random = new(6560);
        Vic6560 chip = new(new PatternVicMemory(), standard);
        byte[] pixels = new byte[chip.Width * chip.Height * 4];
        ulong hash = Offset;
        chip.Write(0, 5);
        chip.Write(1, 25);
        chip.Write(2, 0x96);
        chip.Write(3, 0x2E);
        for (int frame = 0; frame < 12; frame++)
        {
            for (int cycle = 0; cycle < chip.CyclesPerFrame; cycle++)
            {
                if (cycle % 307 == 0) { chip.Write(random.Next(2) == 0 ? 15 : 14, (byte)random.Next()); }
                chip.Tick();
            }

            chip.Render(pixels, scanned: true);
            hash = Mix(hash, pixels);
            chip.Render(pixels, scanned: false);
            hash = Mix(hash, pixels);
        }

        hash.Should().Be(expected);
    }

    /// <summary>
    ///  The VDC's pictures through random memory and random modes, widths, scrolls, attributes and cursors.
    /// </summary>
    /// <param name="version">The chip's version: only 0 can show none of a character's pixels.</param>
    /// <param name="expected">The hash of its pictures.</param>
    [TestMethod]
    [DataRow(0, 1381512839805463697UL)]
    [DataRow(1, 4557483323624808365UL)]
    public void VdcPicturesAreUnchanged(int version, ulong expected)
    {
        Random random = new(8563);
        C128Vdc chip = new(version: version);
        Set(chip, 18, 0);
        Set(chip, 19, 0);
        for (int address = 0; address < 0x4000; address++) { Set(chip, 31, (byte)random.Next()); }
        ulong hash = Offset;
        int drawn = 0;
        for (int step = 0; step < 400; step++)
        {
            Set(chip, 1, (byte)random.Next(1, 90));
            Set(chip, 6, (byte)random.Next(1, 30));
            Set(chip, 9, (byte)random.Next(0, 20));
            foreach (int register in (int[])[10, 11, 12, 13, 14, 15, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29])
            {
                Set(chip, register, (byte)random.Next());
            }

            if (chip.Width <= 0 || chip.Height <= 0) { continue; }
            drawn++;
            byte[] pixels = new byte[chip.Width * chip.Height];
            random.NextBytes(pixels);
            chip.Render(pixels);
            hash = Mix(hash, pixels);
        }

        drawn.Should().BeGreaterThan(300);
        hash.Should().Be(expected);
    }

    /// <summary>
    ///  The serial terminal's screen of every character, with its cursor lit and dark.
    /// </summary>
    [TestMethod]
    public void TerminalFramesAreUnchanged()
    {
        QuietSerialLine line = new();
        SerialTerminal terminal = new(line, cyclesPerFrame: 1);
        byte[] pixels = new byte[terminal.Width * terminal.Height * 4];
        ulong hash = Offset;
        for (int index = 0; index < 1500; index++) { line.Transmitted?.Invoke((byte)(0x20 + (index % 95))); }
        for (int step = 0; step < 4; step++)
        {
            terminal.Render(pixels, scanned: false);
            hash = Mix(hash, pixels);
            for (int frame = 0; frame < 30; frame++) { terminal.Tick(); }
        }

        hash.Should().Be(460210841275148229UL);
    }

    private static void Set(C128Vdc chip, int register, byte value)
    {
        chip.Write(0, (byte)register);
        chip.Write(1, value);
    }

    private static ulong Mix(ulong hash, ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes) { hash = (hash ^ value) * 0x0000_0100_0000_01B3; }
        return hash;
    }
}
