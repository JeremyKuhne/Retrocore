// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Media.Altair;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  A CP/M disk image is known for its machine's and keeps its format when its files change, and the <c>--cpm</c>
///  command does so to a file. The disks are made here, empty but for their directories; <see cref="CpmSystemDiskTests"/>
///  has the machines' own.
/// </summary>
[TestClass]
public sealed class CpmVolumeTests
{
    /// <summary>
    ///  Each machine's image is recognized, takes a file, gives it back and deletes it, which leaves the
    ///  directory with no files.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="extension">The image's extension; a Model 4's <c>.dsk</c> is a DMK image here.</param>
    [TestMethod]
    [DataRow("SoftCard")]
    [DataRow("Altair")]
    [DataRow("Kaypro II")]
    [DataRow("Model 4")]
    [DataRow("Model 4", ".jv3")]
    public void EachMachinesDiskTakesAFile(string machine, string extension = ".dsk")
    {
        byte[] image = Blank(machine, extension);
        byte[] before = [.. image];
        CpmVolume volume = CpmVolume.Read(image, extension);
        volume.Machine.Should().Be(machine);
        volume.List().Should().BeEmpty();
        byte[] contents = [.. Enumerable.Range(0, 20 * 1024).Select(index => (byte)(index * 11))];

        byte[] changed = volume.Inject("2:Data.Bin", contents);
        image.Should().Equal(before, "a change makes a new image");
        changed.Should().HaveSameCount(image);
        CpmVolume added = CpmVolume.Read(changed, extension);
        added.List().Select(file => file.Path).Should().Equal("2:DATA.BIN");
        added.Read("2:data.bin").Should().Equal(contents);
        added.FreeBytes.Should().Be(volume.FreeBytes - contents.Length);
        Action other = () => added.Read("DATA.BIN");
        other.Should().Throw<FileNotFoundException>("user 0 has no such file");

        Action again = () => added.Inject("2:DATA.BIN", [1]);
        again.Should().Throw<IOException>().WithMessage("*already has '2:DATA.BIN'*");
        CpmVolume replaced = CpmVolume.Read(added.Inject("2:DATA.BIN", [1], overwrite: true), extension);
        replaced.List().Should().ContainSingle().Which.Length.Should().Be(128);

        CpmVolume.Read(CpmVolume.Read(volume.Inject("NAME", [1]), extension).Inject("name.", [2], overwrite: true), extension).List()
            .Select(file => file.Path).Should().Equal("NAME");

        CpmVolume deleted = CpmVolume.Read(replaced.Delete("2:DATA.BIN"), extension);
        deleted.List().Should().BeEmpty();
        deleted.FreeBytes.Should().Be(volume.FreeBytes);
    }

    /// <summary>
    ///  A disk whose directory is not CP/M's is refused, whatever its size, and so are an image of
    ///  no machine's size and one in an order that is not read.
    /// </summary>
    [TestMethod]
    public void OtherDisksAreRefused()
    {
        Action zeros = () => CpmVolume.Read(new byte[CpmSectorOrder.SoftCardBytes], ".dsk");
        zeros.Should().Throw<InvalidDataException>().WithMessage("*SoftCard's CP/M disk, but its directory is not CP/M's.");
        Action small = () => CpmVolume.Read(new byte[1000], ".dsk");
        small.Should().Throw<InvalidDataException>().WithMessage("The image is not a SoftCard, Altair or Kaypro II CP/M disk*");
        Action order = () => CpmVolume.Read(Blank("SoftCard", ".dsk"), ".po");
        order.Should().Throw<InvalidDataException>().WithMessage("*from a DOS-order one*");
    }

    /// <summary>
    ///  The command adds, lists, extracts and deletes files, converting text when asked, and a change that fails leaves
    ///  the image as it was.
    /// </summary>
    [TestMethod]
    public void CommandChangesTheImage()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-cpm-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string disk = Path.Join(folder, "cpm.dsk");
            File.WriteAllBytes(disk, Blank("SoftCard", ".dsk"));
            string notes = Path.Join(folder, "notes.txt");
            File.WriteAllText(notes, "ONE\nTWO\f\n");

            CpmCommand.Run(["add", disk, notes, "--text"]).Should().Be(0);
            CpmCommand.Run(["add", disk, notes, "3:RAW.TXT"]).Should().Be(0);
            CpmVolume volume = CpmVolume.Read(File.ReadAllBytes(disk));
            volume.List().Select(file => file.Path).Should().Equal("NOTES.TXT", "3:RAW.TXT");
            volume.Read("NOTES.TXT")[..12].Should().Equal("ONE\r\nTWO\f\r\n\x1A"u8.ToArray());
            volume.Read("3:RAW.TXT")[..10].Should().Equal("ONE\nTWO\f\n\x1A"u8.ToArray());
            CpmCommand.Run(["files", disk]).Should().Be(0);
            CpmCommand.Run(["files", disk, "--json"]).Should().Be(0);

            string output = Path.Join(folder, "out.txt");
            CpmCommand.Run(["extract", disk, "notes.txt", output, "--text"]).Should().Be(0);
            File.ReadAllText(output).Should().Be("ONE\nTWO\f\n");
            CpmCommand.Run(["extract", disk, "NOTES.TXT", output]).Should().Be(0);
            File.ReadAllBytes(output).Should().Equal(volume.Read("NOTES.TXT"));

            byte[] before = File.ReadAllBytes(disk);
            CpmCommand.Run(["add", disk, notes]).Should().Be(1, "the disk has it");
            CpmCommand.Run(["add", disk, notes, "BAD*NAME"]).Should().Be(1);
            CpmCommand.Run(["add", disk, notes, "X:NOTES.TXT"]).Should().Be(1);
            CpmCommand.Run(["add", disk, notes, "16:NOTES.TXT"]).Should().Be(1);
            string quoted = Path.Join(folder, "quoted.txt");
            File.WriteAllText(quoted, "\u201CONE\u201D\n");
            CpmCommand.Run(["add", disk, quoted, "--text"]).Should().Be(1, "a curly quote is not one byte");
            File.WriteAllBytes(quoted, [0x41, 0xE9, 0x0A]);
            CpmCommand.Run(["add", disk, quoted, "--text"]).Should().Be(1, "the file is not UTF-8");
            CpmCommand.Run(["delete", disk, "GONE.TXT"]).Should().Be(1);
            CpmCommand.Run(["delete", disk, "NOTES.TXT", "--text"]).Should().Be(2);
            CpmCommand.Run(["files", disk, "--jsn"]).Should().Be(2);
            CpmCommand.Run(["files", Path.Join(folder, "none.dsk")]).Should().Be(1);
            File.ReadAllBytes(disk).Should().Equal(before, "a failed change leaves the image");

            CpmCommand.Run(["add", disk, notes, "--overwrite"]).Should().Be(0);
            CpmCommand.Run(["delete", disk, "3:RAW.TXT"]).Should().Be(0);
            volume = CpmVolume.Read(File.ReadAllBytes(disk));
            volume.List().Select(file => file.Path).Should().Equal("NOTES.TXT");
            volume.Read("NOTES.TXT")[..10].Should().Equal("ONE\nTWO\f\n\x1A"u8.ToArray());
            Directory.GetFiles(folder).Should().HaveCount(4, "the disk, the two texts and the output, and no temporary file");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // A disk formatted with $E5 throughout, as CP/M's formatters leave one, in the machine's image format.
    private static byte[] Blank(string machine, string extension)
    {
        switch (machine)
        {
            case "SoftCard":
            {
                byte[] image = new byte[CpmSectorOrder.SoftCardBytes];
                image.AsSpan().Fill(0xE5);
                return image;
            }

            case "Kaypro II":
            {
                byte[] image = new byte[KayproFormat.SingleSidedLength];
                image.AsSpan().Fill(0xE5);
                return image;
            }

            case "Altair":
            {
                byte[] image = new byte[AltairDisk.ImageBytes];
                byte[] records = new byte[CpmSectorOrder.Altair(image).Length];
                records.AsSpan().Fill(0xE5);
                CpmSectorOrder.Altair(image, records);
                return image;
            }

            default:
            {
                FloppyDisk disk = new();
                for (int track = 0; track < 40; track++)
                {
                    disk.Format(track, 0, [.. Enumerable.Range(1, 18).Select(sector =>
                    {
                        byte[] data = new byte[256];
                        data.AsSpan().Fill(0xE5);
                        return new FloppySector((byte)track, 0, (byte)sector, data, doubleDensity: true);
                    })]);
                }

                return extension == ".jv3" ? Jv3Format.Write(disk) : DmkFormat.Write(disk);
            }
        }
    }
}
