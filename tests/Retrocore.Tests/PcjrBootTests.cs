// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Pc;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The PCjr on its own BIOS: its power-on tests, Cassette BASIC, cartridges and IBM's PC DOS 2.10.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_PCJR_ROMS</c> names a folder with MAME's <c>ibmpcjr</c> set unzipped in its own folder (the plans
///   repository's <c>RetroCore/assets/pcjr-roms/extract</c>), and <c>RETROCORE_PCJR_MEDIA</c> one with the cartridges
///   and diskettes (<c>RetroCore/assets/pcjr-media</c>).
///  </para>
///  <para>
///   Without the ROMs the machine runs the SDK's build of them, and the tests of BASIC are skipped, as it hasn't
///   Cassette BASIC.
///  </para>
/// </remarks>
[TestClass]
public class PcjrBootTests
{
    private const string Roms = "RETROCORE_PCJR_ROMS";
    private const string Media = "RETROCORE_PCJR_MEDIA";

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

    // The dumps, else the SDK's build of the same ROMs, which has no Cassette BASIC.
    private static PcjrMachine Create(PcjrOptions options) => new(
        string.IsNullOrEmpty(Environment.GetEnvironmentVariable(Roms))
            ? PcSdkModules.BuildPcjr(directory: null)
            : new(LoadOrSkip(Roms, "ibmpcjr", "bios.rom"), LoadOrSkip(Roms, "ibmpcjr", "cga.chr")),
        options);

    // The 40 columns of text, a line to each.
    private static string Screen(PcjrMachine machine)
    {
        const int Columns = 40;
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

    private static void WaitFor(PcjrMachine machine, string text, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            if (Screen(machine).Contains(text, StringComparison.Ordinal)) { return; }
            machine.Run(PcTiming.ClockHertz / 10);
        }

        Assert.Fail($"No \"{text}\" in {seconds} s:{Screen(machine)}");
    }

    private static void Type(PcjrMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
    }

    /// <summary>
    ///  After the power-on tests Cassette BASIC runs what is typed, the characters that need Alt too.
    /// </summary>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="free">What BASIC has left.</param>
    [TestMethod]
    [DataRow(64, "45020 Bytes free")]
    [DataRow(128, "62940 Bytes free")]
    public void CassetteBasicRuns(int kilobytes, string free)
    {
        _ = LoadOrSkip(Roms, "ibmpcjr", "bios.rom");
        PcjrMachine machine = Create(new() { RamKilobytes = kilobytes, HasDisketteDrive = false });
        WaitFor(machine, "\nOk", seconds: 15);
        Screen(machine).Should().Contain("Version C1.20").And.Contain(free);

        const string Symbols = " !#$%&'()*+,-./0123456789:;<=>?@ABCXYZ[\\]^_`abcxyz{|}~";
        Type(machine, "PRINT \"" + Symbols + "\"\r");
        WaitFor(machine, "\nOk" + new string(' ', 38) + "\nPRINT", seconds: 1);
        machine.Run(15UL * PcTiming.ClockHertz);
        string[] lines = Screen(machine).Split('\n');
        int printed = Array.FindIndex(lines, line => line.StartsWith(" !#$%", StringComparison.Ordinal));
        printed.Should().BePositive();
        string.Concat(lines[printed], lines[printed + 1].AsSpan(0, Symbols.Length - 40)).Should().Be(Symbols);

        // The composite output's color is off until a program asks for it.
        machine.Bus.Video.Mode.Should().Be(0x0C);
        Type(machine, "SCREEN 0,1\r");
        machine.Run(4UL * PcTiming.ClockHertz);
        machine.Bus.Video.Mode.Should().Be(0x08);
    }

    /// <summary>
    ///  Cartridge BASIC takes Cassette BASIC's place, and draws in the 16-color mode of 320 dots.
    /// </summary>
    [TestMethod]
    public void CartridgeBasicDraws()
    {
        _ = LoadOrSkip(Roms, "ibmpcjr", "bios.rom");
        PcjrMachine machine = Create(new() { HasDisketteDrive = false });
        machine.SetCartridge(0, new(LoadOrSkip(Media, "cartridges", "basic.bin")));
        WaitFor(machine, "\nOk", seconds: 15);
        Screen(machine).Should().Contain("Version J1.00");
        Type(machine, "CLEAR ,,,32768\r");
        machine.Run(3UL * PcTiming.ClockHertz);
        Type(machine, "SCREEN 5:LINE (0,0)-(319,199),4,BF\r");
        machine.Run(12UL * PcTiming.ClockHertz);
        machine.Bus.Video.Mode.Should().Be(0x1B);
        int pixel = ((240 * PcjrVideo.FrameWidth) + 352) * 4;
        machine.Bus.Video.RenderBitmap().AsSpan(pixel, 3).ToArray().Should().Equal((byte)0xAA, (byte)0x00, (byte)0x00);
    }

    /// <summary>
    ///  A game's cartridge starts with no diskette: Pitfall II needs the lower chip select.
    /// </summary>
    [TestMethod]
    public void AGameStarts()
    {
        PcjrMachine machine = Create(new() { HasDisketteDrive = false });
        machine.SetCartridge(0, new(LoadOrSkip(Media, "cartridges", "pitfall2.bin")));
        machine.Run(20UL * PcTiming.ClockHertz);
        machine.Bus.Video.Mode.Should().Be(0x1A);

        // The game runs, not the machine's error messages, and draws in many colors.
        machine.Bus.Video.RenderBitmap().Chunk(4).Select(pixel => (pixel[0], pixel[1], pixel[2])).Distinct()
            .Count().Should().BeGreaterThan(8);
    }

    /// <summary>
    ///  PC DOS 2.10 starts from its diskette, which the BIOS reads by polling, and lists it.
    /// </summary>
    [TestMethod]
    public void PcDosStarts()
    {
        PcjrMachine machine = Create(new());
        PcjrDisketteAdapter diskette = machine.Bus.Diskette
            ?? throw new InvalidOperationException("The machine has a drive.");

        diskette.Drives.Insert(0, PcDiskFormat.Read(LoadOrSkip(Media, "disks", "pcdos210-1.img")));
        WaitFor(machine, "Enter new date", seconds: 30);
        Type(machine, "\r");
        WaitFor(machine, "Enter new time", seconds: 5);
        Type(machine, "\r");
        WaitFor(machine, "\nA>", seconds: 10);
        Type(machine, "DIR *.COM\r");
        WaitFor(machine, "bytes free", seconds: 20);
        Screen(machine).Should().Contain("COMMAND  COM");
    }
}
