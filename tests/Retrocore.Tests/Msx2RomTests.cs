// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The NMS 8250's own ROMs on the model: MSX BASIC 2.1, its disks and clock.
/// </summary>
[TestClass]
public class Msx2RomTests
{
    /// <summary>
    ///  Disk BASIC formats a blank disk on both sides, saves a program there and copies it to the second drive, and
    ///  what it wrote reads as a volume.
    /// </summary>
    [TestMethod]
    public void BasicFormatsAndSaves()
    {
        (MsxMachine machine, MsxDiskInterface disks) = Basic();
        FloppyDisk disk = new();
        FloppyDisk second = new();
        disks.Chip.Insert(0, disk);
        disks.Chip.Insert(1, second);
        foreach (char drive in "ab")
        {
            Type(machine, $"call format\r{drive}2", seconds: 2);
            Screen(machine).Should().Contain("Strike a key when ready");
            Type(machine, "\r", seconds: 100);
            Screen(machine).Should().Contain("Format complete\nOk");
        }

        Type(machine, "10 print 6*7\rsave\"answer.bas\"\r", seconds: 5);
        Type(machine, "copy\"answer.bas\" to \"b:\"\r", seconds: 8);
        Type(machine, "new\rload\"b:answer.bas\",r\r", seconds: 5);
        Screen(machine).Should().Contain("\n42\nOk");
        FatVolume volume = Volume(disk);
        volume.List().Should().ContainSingle();
        volume.Problems.Should().BeEmpty();
        StDiskFormat.Encode(disk).Bytes.Should().HaveCount(720 * 1024);
        Volume(second).Read("ANSWER.BAS").Should().Equal(volume.Read("ANSWER.BAS"));
    }

    /// <summary>
    ///  BASIC reads the date from the clock, sets it, and keeps its screen's settings in the clock's memory through a
    ///  reset.
    /// </summary>
    [TestMethod]
    public void BasicUsesTheClock()
    {
        (MsxMachine machine, _) = Basic();
        machine.Bus.Clock?.SetTime(new(1986, 5, 4, 3, 2, 1, DateTimeKind.Unspecified), 1980);
        Type(machine, "get date a$:?a$\r");
        Screen(machine).Should().Contain("05/04/86");
        Type(machine, "set date \"12/31/89\"\r");
        Digits(machine, 0)[7..].Should().Equal([1, 3, 2, 1, 9, 0], "December 31, 1989, counted from 1980");
        Type(machine, "width 33:color 10,1,1:set screen\r");
        machine.Reset();
        machine.Run(12UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("Disk BASIC");
        Work(machine, 0xF3B0).Should().Be(33, "LINLEN");
        Work(machine, 0xF3E9).Should().Be(10, "FORCLR");
    }

    private static (MsxMachine Machine, MsxDiskInterface Disks) Basic()
    {
        (MsxRoms roms, MsxDiskInterface disks) = MsxMameTraces.LoadNmsOrSkip();
        MsxMachine machine = MsxMachine.CreateNms8250(roms, disks);
        machine.Run(12UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("MSX BASIC version 2.1").And.Contain("Disk BASIC version 1.0\nOk");
        return (machine, disks);
    }

    private static FatVolume Volume(FloppyDisk disk) =>
        FatVolume.Read(StDiskFormat.Encode(disk).Bytes, FatMedium.Floppy)
            ?? throw new AssertFailedException("The disk has no volume.");

    // Types on the keyboard, then runs on.
    private static void Type(MsxMachine machine, string text, double seconds = 1)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.Run(10_000); }
        machine.Run((ulong)(seconds * MsxTiming.ClockHertz));
    }

    // The digits of one of the clock's blocks.
    private static byte[] Digits(MsxMachine machine, int block)
    {
        Rp5c01 clock = machine.Bus.Clock ?? throw new AssertFailedException("There is no clock.");
        clock.Write(0xD, (byte)(8 | block));
        return [.. Enumerable.Range(0, 13).Select(clock.Read)];
    }

    private static byte Work(MsxMachine machine, ushort address) => machine.Bus.Ram[machine.Bus.RamIndex(address)];

    // The text screen's lines, whose names are at $0000.
    private static string Screen(MsxMachine machine)
    {
        string[] lines = new string[24];
        for (int row = 0; row < lines.Length; row++)
        {
            ReadOnlySpan<byte> line = MsxMameTraces.VideoMemory(machine.Bus).Slice(row * 40, 40);
            lines[row] = Encoding.Latin1.GetString(line).Trim();
        }

        return string.Join('\n', lines);
    }
}
