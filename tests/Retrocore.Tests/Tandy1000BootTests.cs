// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Tandy1000;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy 1000 and 1000 SX on their own BIOS and Tandy's MS-DOS 3.20.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_TANDY1000_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans
///   repository's <c>RetroCore/assets/tandy1000-roms/extract</c>), and <c>RETROCORE_TANDY1000_MEDIA</c> one with the
///   disk images (<c>RetroCore/assets/tandy1000-media</c>).
///  </para>
/// </remarks>
[TestClass]
public class Tandy1000BootTests
{
    // The BIOS tests all the RAM, so less of it starts sooner; MS-DOS and GW-BASIC fit in this.
    private const int Memory256K = 0x40000;

    private const ulong DotsPerSecond = 14_318_182;

    private static byte[] LoadOrSkip(string variable, params ReadOnlySpan<string> parts)
    {
        string? folder = Environment.GetEnvironmentVariable(variable);
        string? path = folder is null ? null : Path.Join([folder, .. parts]);
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set {variable} to a folder with {parts[^1]}.");
        }

        return File.ReadAllBytes(path);
    }

    private static Tandy1000Machine Create(Tandy1000Model model, string? disk)
    {
        const string Roms = "RETROCORE_TANDY1000_ROMS";
        byte[] characters = LoadOrSkip(Roms, "t1000", "video-array.chr");
        byte[] bios = model == Tandy1000Model.Tandy1000
            ? LoadOrSkip(Roms, "t1000", "v010100.f0")
            : LoadOrSkip(Roms, "t1000sx", "8040328.u41");

        Tandy1000Machine machine = new(new(bios, characters), model, Memory256K);
        if (disk is not null)
        {
            machine.Bus.Floppy.Insert(0, StDiskFormat.Read(LoadOrSkip("RETROCORE_TANDY1000_MEDIA", disk)));
        }

        return machine;
    }

    private static string Screen(Tandy1000Machine machine)
    {
        const int Columns = 80;
        char[] text = new char[(Columns + 1) * 25];
        for (int position = 0, cell = 0; position < text.Length; position++)
        {
            if (position % (Columns + 1) == 0)
            {
                text[position] = '\n';
                continue;
            }

            byte code = machine.Bus.Peek((uint)(0xB8000 + (cell++ * 2)));
            text[position] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
        }

        return new(text);
    }

    private static void WaitFor(Tandy1000Machine machine, string text, int seconds)
    {
        ulong end = machine.Bus.Dots + ((ulong)seconds * DotsPerSecond);
        while (!Screen(machine).Contains(text, StringComparison.Ordinal))
        {
            if (machine.Bus.Dots >= end) { Assert.Fail($"No \"{text}\" in {seconds} s:{Screen(machine)}"); }
            machine.RunTo(machine.Bus.Dots + (DotsPerSecond / 10));
        }
    }

    private static void Type(Tandy1000Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
    }

    /// <summary>
    ///  Without a disk, the BIOS signs on.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">The BIOS's version.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000, "BIOS ROM version 01.01.00")]
    [DataRow(Tandy1000Model.Tandy1000Sx, "BIOS ROM version 01.02.00")]
    public void TheBiosSignsOn(Tandy1000Model model, string version)
    {
        Tandy1000Machine machine = Create(model, disk: null);
        WaitFor(machine, version, seconds: 20);
        machine.Bus.MemoryControl.Should().Be(0x02);
        machine.Bus.DotsPerClock.Should().Be(model == Tandy1000Model.Tandy1000 ? 3 : 2);
    }

    /// <summary>
    ///  MS-DOS starts, GW-BASIC loads from its disk, and a program draws in the 16-color 320-dot mode.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void MsDosRunsBasic(Tandy1000Model model)
    {
        Tandy1000Machine machine = Create(model, "msdos320-disk1.img");
        WaitFor(machine, "Enter new date", seconds: 30);
        Type(machine, "\r");
        WaitFor(machine, "Enter new time", seconds: 5);
        Type(machine, "\r");
        WaitFor(machine, "\nA>", seconds: 10);
        (machine.Bus.Video.Mode & 0x04).Should().Be(0, "the composite output is in color");
        Type(machine, "basic\r");
        WaitFor(machine, "\nOk", seconds: 15);

        Type(machine, "clear ,,,32768\r");
        WaitFor(machine, "clear ,,,32768", seconds: 5);
        Type(machine, "screen 5:line(0,0)-(319,199),4,bf\r");
        machine.RunTo(machine.Bus.Dots + (5 * DotsPerSecond));
        machine.Bus.Video.Mode.Should().Be(0x0B);
        machine.Bus.Video.ModeControl.Should().Be(0x14);
        machine.Bus.Peek(0xB8000 + (12 * 160) + 80).Should().Be(0x44);

        // The same color on the screen, dark red.
        int pixel = ((240 * machine.Bus.Video.Width) + 352) * 4;
        machine.Bus.Video.RenderBitmap().AsSpan(pixel, 3).ToArray().Should().Equal((byte)0xAA, (byte)0x00, (byte)0x00);
    }
}
