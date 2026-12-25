// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Debug;
using Retrocore.Media;
using Retrocore.Media.Altair;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  A CP/M disk image is known for its machine's and keeps its format when its files change, and the <c>--cpm</c>
///  command does so to a file. The disks are made here, empty but for their directories; <see cref="CpmSystemDiskTests"/>
///  has the machines' own.
/// </summary>
[TestClass]
public sealed partial class CpmVolumeTests
{
    /// <summary>
    ///  Each machine's disk is a media volume, which lists every user's files, gives their records and hides a system
    ///  file; a blank disk is one with no files.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="format">The image's format.</param>
    /// <param name="blocks">The disk's blocks.</param>
    /// <param name="directory">The blocks its directory takes.</param>
    [TestMethod]
    [DataRow("SoftCard", ".dsk", "DOS order", 128, 2)]
    [DataRow("SoftCard", ".po", "ProDOS order", 128, 2)]
    [DataRow("Altair", ".dsk", "Altair 8-inch", 150, 2)]
    [DataRow("Altair Minidisk", ".dsk", "Altair Minidisk", 62, 1)]
    [DataRow("8-inch", ".dsk", "8-inch sectors", 243, 2)]
    [DataRow("Kaypro II", ".img", "Kaypro sectors", 195, 4)]
    [DataRow("Kaypro 4", ".img", "Kaypro sectors", 197, 2)]
    [DataRow("Model 4", ".dmk", "DMK", 85, 2)]
    [DataRow("Model 4", ".jv3", "JV3", 85, 2)]
    public void EachMachinesDiskIsAVolume(string machine, string extension, string format, int blocks, int directory)
    {
        byte[] image = Blank(machine, extension);
        string known = extension == ".po" ? ".dsk" : extension;
        Volume(image).List().Should().BeEmpty();
        Volume(image).Space?.Free.Should().Be(blocks - directory);

        byte[] contents = [.. Enumerable.Range(0, 20 * 1024).Select(index => (byte)(index * 11))];
        image = CpmVolume.Read(image, known).Inject("DATA.BIN", contents);
        image = CpmVolume.Read(image, known).Inject("3:DATA.BIN", [1]);
        image = CpmVolume.Read(image, known).Inject("README", [2]);
        if (extension == ".po") { image = DosDisk.FromProDosOrder(image); }

        IMediaVolume volume = Volume(image);
        volume.FileSystem.Should().Be($"CP/M ({machine})");
        volume.List().Select(file => (file.Path, file.Length, file.Hidden)).Should().Equal(
            ("DATA.BIN", 20 * 1024, false),
            ("3:DATA.BIN", 128, false),
            ("README", 128, false));

        volume.Read("DATA.BIN").Should().Equal(contents);
        volume.Read("3:DATA.BIN")[0].Should().Be(1);
        volume.Read("readme")[0].Should().Be(2);
        volume.Export("3:DATA.BIN").Name.Should().Be("3%3ADATA.BIN");
        VolumeSpace space = volume.Space ?? throw new InvalidOperationException("CP/M's room is known.");
        space.Total.Should().Be(blocks);
        int taken = (20 * 1024 / space.UnitBytes) + 2;
        space.Free.Should().Be(blocks - directory - taken);

        IMediaVolume Volume(byte[] disk)
        {
            MediaReading reading = MediaRecognizer.Read(disk, extension)[0];
            reading.Format.Should().Be(format);
            return reading.Volumes.Should().ContainSingle().Subject;
        }
    }

    /// <summary>
    ///  A Kaypro's disk reads from an IMD image too, but not with a sector missing.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("Kaypro II")]
    [DataRow("Kaypro 4")]
    public void KayproDisksReadFromImd(string machine)
    {
        FloppyDisk disk = KayproFormat.Read(CpmVolume.Read(Blank(machine, ".img")).Inject("FILE.TXT", [1]));
        MediaReading reading = MediaRecognizer.Read(ImdFormat.Encode(disk).Bytes, "imd")[0];
        reading.Format.Should().Be("IMD");
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Subject;
        volume.FileSystem.Should().Be($"CP/M ({machine})");
        volume.Read("FILE.TXT")[0].Should().Be(1);

        FloppyDisk partial = new();
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            foreach (FloppySector sector in sectors.Skip(cylinder == 39 ? 1 : 0))
            {
                partial.Add(cylinder, side, sector);
            }
        }

        MediaRecognizer.Read(ImdFormat.Encode(partial).Bytes, "imd")[0].Volumes.Should().BeEmpty();
    }

    /// <summary>
    ///  Kaypro's CP/M disk for the Kaypro 4 reads the same from its sectors' image and its IMD one.
    /// </summary>
    [TestMethod]
    public void AKaypro4SystemDiskReads()
    {
        string path = Path.Join(KayproTests.External, "kaypro4-cpm22f.img");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is not there."); }
        IMediaVolume volume = MediaRecognizer.Read(File.ReadAllBytes(path), "img")[0].Volumes.Should().ContainSingle().Subject;
        volume.FileSystem.Should().Be("CP/M (Kaypro 4)");
        volume.List().Should().HaveCount(30);
        volume.List().Select(file => file.Problem).Should().OnlyContain(problem => string.IsNullOrEmpty(problem));
        volume.Space?.Free.Should().Be(64);
        volume.Read("STAT.COM").Should().HaveCount(5248);

        IMediaVolume imd = MediaRecognizer.Read(File.ReadAllBytes(Path.ChangeExtension(path, ".imd")), "imd")[0].Volumes[0];
        imd.List().Should().Equal(volume.List());
        foreach (MediaFile file in volume.List()) { imd.Read(file.Path).Should().Equal(volume.Read(file.Path)); }
    }

    /// <summary>
    ///  A system file is hidden, as <c>DIR</c> leaves it out, and a file whose block the disk does not have makes the
    ///  directory another system's. So does an unused directory on a disk with something else on it.
    /// </summary>
    [TestMethod]
    public void OnlyCpmsDirectoryIsAVolume()
    {
        byte[] image = CpmVolume.Read(Blank("Kaypro II", ".img")).Inject("SYSTEM.COM", [1]);
        int entry = image.AsSpan().IndexOf("SYSTEM  COM"u8) - 1;
        image[entry + 10] |= 0x80;
        MediaRecognizer.Read(image, "img")[0].Volumes[0].List().Should().ContainSingle().Which.Hidden.Should().BeTrue();
        image[entry + 16] = 0xFE;
        MediaRecognizer.Read(image, "img")[0].Volumes.Should().BeEmpty();

        // The system goes on in the directory's own blocks, 2 and 3, of the 1K ones after track 0's 5K.
        image = Blank("Kaypro II", ".img");
        image[(5 + 2) * 1024] = 0;
        MediaRecognizer.Read(image, "img")[0].Volumes.Should().ContainSingle();
        image[^1] = 0;
        MediaRecognizer.Read(image, "img")[0].Volumes.Should().BeEmpty();
    }

    /// <summary>
    ///  A SoftCard disk whose extension is the other sector order's reads in its own once its directory shows it, and in
    ///  both before.
    /// </summary>
    [TestMethod]
    public void TheDirectoryGivesTheSectorOrder()
    {
        byte[] image = Blank("SoftCard", ".dsk");
        for (int file = 0; file < 9; file++)
        {
            image = CpmVolume.Read(image).Inject($"FILE{file}", [(byte)file]);
            IReadOnlyList<MediaReading> readings = MediaRecognizer.Read(image, "po");
            readings.Should().HaveCount(file < 8 ? 2 : 1);
            readings[^1].Format.Should().Be("DOS order");
            readings[^1].Volumes[0].Read($"FILE{file}")[0].Should().Be((byte)file);
        }
    }

    /// <summary>
    ///  A file whose entry makes it longer than the disk is listed with a problem, not read.
    /// </summary>
    [TestMethod]
    public void AHugeFileIsNotRead()
    {
        byte[] image = CpmVolume.Read(Blank("Kaypro II", ".img")).Inject("HUGE.DAT", [1]);
        image[image.AsSpan().IndexOf("HUGE    DAT"u8) + 13] = 0x3F;
        IMediaVolume volume = MediaRecognizer.Read(image, "img")[0].Volumes[0];
        volume.List().Should().ContainSingle().Which.Problem.Should().Contain("longer than the disk");
        Action read = () => volume.Read("HUGE.DAT");
        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A SoftCard III's file that takes more than the SoftCard's 128 blocks, on the reserved tracks, reads.
    /// </summary>
    [TestMethod]
    public void AFileOnTheReservedTracksReads()
    {
        byte[] records = [.. Enumerable.Repeat((byte)0xE5, CpmSectorOrder.SoftCardBytes)];
        for (int extent = 0; extent < 9; extent++)
        {
            Span<byte> entry = records.AsSpan(0x3000 + (extent * 32), 32);
            entry.Clear();
            "BIG     DAT"u8.CopyTo(entry[1..]);
            entry[12] = (byte)extent;
            int blocks = extent < 8 ? 16 : 10;
            entry[15] = (byte)(blocks * 8);
            for (int block = 0; block < blocks; block++) { entry[16 + block] = (byte)(2 + (extent * 16) + block); }
        }

        records[0] = 0x42;
        byte[] image = new byte[records.Length];
        CpmSectorOrder.SoftCard(image, records);
        byte[] contents = MediaRecognizer.Read(image, "dsk")[0].Volumes[0].Read("BIG.DAT");
        contents.Should().HaveCount(138 * 1024);
        contents[126 * 1024].Should().Be(0x42, "block 128 is the first reserved track's start");
    }

    /// <summary>
    ///  Checks that a disk's volume lists the files that a machine's <c>DIR</c> printed.
    /// </summary>
    /// <param name="screen">The machine's screen.</param>
    /// <param name="image">The disk's image.</param>
    /// <param name="extension">Its extension.</param>
    internal static void ListsWhatDirDoes(string screen, byte[] image, string extension)
    {
        IMediaVolume volume = MediaRecognizer.Read(image, extension)[0].Volumes[0];
        volume.FileSystem.Should().StartWith("CP/M");

        // Each name is after a colon, eight columns wide, with a space before its type.
        Printed().Matches(screen).Select(match => $"{match.Groups[1].Value.TrimEnd()}.{match.Groups[2].Value.TrimEnd()}").Should().Equal(
            volume.List().Where(file => !file.Hidden && file.Path == file.Name).Select(file => file.Name));
    }

    [GeneratedRegex(": ([^:\\n]{8}) ([^:\\n]{1,3})")]
    private static partial Regex Printed();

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
    [DataRow("Kaypro 4")]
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
        small.Should().Throw<InvalidDataException>().WithMessage("The image is not a SoftCard, Altair, 8-inch or Kaypro CP/M disk*");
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

    /// <summary>
    ///  Makes a disk formatted with <c>$E5</c> throughout, as CP/M's formatters leave one.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="extension">The extension of the machine's image format to make.</param>
    /// <returns>The image.</returns>
    internal static byte[] Blank(string machine, string extension)
    {
        switch (machine)
        {
            case "SoftCard":
            {
                byte[] image = new byte[CpmSectorOrder.SoftCardBytes];
                image.AsSpan().Fill(0xE5);
                return image;
            }

            case "8-inch":
            {
                byte[] image = new byte[Ibm3740Format.Length];
                image.AsSpan().Fill(0xE5);
                return image;
            }

            case "Kaypro II" or "Kaypro 4":
            {
                byte[] image = new byte[machine == "Kaypro 4" ? KayproFormat.DoubleSidedLength : KayproFormat.SingleSidedLength];
                image.AsSpan().Fill(0xE5);
                return image;
            }

            case "Altair" or "Altair Minidisk":
            {
                AltairDiskLayout layout = machine == "Altair" ? AltairDiskLayout.EightInch : AltairDiskLayout.Minidisk;
                byte[] image = new byte[layout.ImageBytes];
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
