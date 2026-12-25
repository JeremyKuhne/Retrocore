// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's disk drives: their images and their firmware.
/// </summary>
[TestClass]
public class AdamDiskTests
{
    /// <summary>
    ///  A 160K or 320K image reads as 40 tracks of eight 512-byte MFM sectors numbered 1 to 8 a side, all of side 0
    ///  first, and writes back byte for byte.
    /// </summary>
    /// <param name="length">The image's length.</param>
    [TestMethod]
    [DataRow(AdamDiskFormat.SingleSidedLength)]
    [DataRow(AdamDiskFormat.DoubleSidedLength)]
    public void ImageRoundTrips(int length)
    {
        byte[] image = new byte[length];
        new Random(length).NextBytes(image);

        FloppyDisk disk = AdamDiskFormat.Read(image);
        disk.Sides.Should().Be(length == AdamDiskFormat.DoubleSidedLength ? 2 : 1);
        IReadOnlyList<FloppySector> track = disk.Track(cylinder: 39, side: disk.Sides - 1);
        track.Select(sector => (int)sector.Sector).Should().Equal(1, 2, 3, 4, 5, 6, 7, 8);
        foreach (FloppySector sector in track)
        {
            sector.DoubleDensity.Should().BeTrue();
            sector.Data.Length.Should().Be(512);
            sector.Track.Should().Be(39);
        }

        int last = ((((disk.Sides - 1) * 40) + 39) * 4096) + (7 * 512);
        track[7].Data.ToArray().Should().Equal(image.AsSpan(last, 512).ToArray());

        EncodedImage encoded = AdamDiskFormat.Encode(disk);
        encoded.IsLossless.Should().BeTrue();
        encoded.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  An image of another length is refused.
    /// </summary>
    [TestMethod]
    public void OtherLengthsAreRefused()
    {
        Action read = () => AdamDiskFormat.Read(new byte[AdamDiskFormat.SingleSidedLength - 512]);
        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  With CP/M 2.2's disk in either disk drive and the other empty, EOS boots it from disk, beside a Data Pack drive
    ///  with no pack as an Adam has, and CP/M shows its prompt within 20 seconds of power-on.
    /// </summary>
    /// <param name="secondDrive">Whether the disk goes in the second drive.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CpmBoots(bool secondDrive)
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms(dataPack: true, disk: true);
        string image = AdamMameTraces.ExtractDiskOrSkip("cpm", "cp-m 2.2 v1.50 (1984) (coleco).dsk");
        try
        {
            AdamMachine machine = new(roms);
            AdamDiskController drive = (secondDrive ? machine.Bus.Disk2 : machine.Bus.Disk)
                ?? throw new InvalidOperationException("No drive.");

            drive.Insert(AdamDiskFormat.Read(File.ReadAllBytes(image)));
            for (int second = 0; second < 20; second++)
            {
                machine.Run((ulong)ColecoTiming.ClockHertz);
                if (Lines(machine.Bus.Video).Contains("A0>")) { return; }
            }

            Assert.Fail("No prompt:\n" + string.Join('\n', Lines(machine.Bus.Video)));
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  A new disk with the CP/M disk's system and a file starts CP/M, which lists the file and shows its text.
    /// </summary>
    [TestMethod]
    public void CpmStartsFromANewDisk()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms(dataPack: true, disk: true);
        string path = AdamMameTraces.ExtractDiskOrSkip("cpm", "cp-m 2.2 v1.50 (1984) (coleco).dsk");
        try
        {
            IMediaVolume system = MediaRecognizer.Read(File.ReadAllBytes(path), ".dsk")[0].Volumes[0];
            byte[] image = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-adam"), ".dsk", system: system);
            image = ((IEditableVolume)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0]).Write("BIG.BIN", new byte[40_000]);
            image = ((IEditableVolume)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0]).Write("HELLO.TXT", "FROM OUTSIDE\r\n"u8);

            AdamMachine machine = new(roms);
            AdamDiskController drive = machine.Bus.Disk ?? throw new InvalidOperationException("No drive.");
            drive.Insert(AdamDiskFormat.Read(image));
            RunUntil(machine, "A0>");
            foreach (char key in "DIR\rTYPE HELLO.TXT\r") { machine.Bus.Typing.Type(key).Should().BeTrue(); }
            RunUntil(machine, "FROM OUTSIDE");
            string.Join('\n', Lines(machine.Bus.Video)).Should().Contain("BIG     .BIN  40k");
        }
        finally
        {
            File.Delete(path);
        }
    }

    private static void RunUntil(AdamMachine machine, string line)
    {
        for (int second = 0; second < 30; second++)
        {
            machine.Run((ulong)ColecoTiming.ClockHertz);
            if (Lines(machine.Bus.Video).Contains(line)) { return; }
        }

        Assert.Fail($"No {line}:\n" + string.Join('\n', Lines(machine.Bus.Video)));
    }

    // The screen's lines that aren't blank, trimmed, from the name table; codes that aren't printable ASCII show as
    // dots.
    private static string[] Lines(Tms9918 video)
    {
        int columns = (video.Registers[1] & 0x10) != 0 ? 40 : 32;
        int names = (video.Registers[2] & 0x0F) * 0x400;
        List<string> lines = [];
        char[] row = new char[columns];
        for (int line = 0; line < 24; line++)
        {
            for (int column = 0; column < columns; column++)
            {
                byte code = video.Memory[names + (line * columns) + column];
                row[column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            string text = new string(row).Trim();
            if (text.Length > 0)
            {
                lines.Add(text);
            }
        }

        return [.. lines];
    }
}
