// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The CP/M disks of the Commodore 64 and 128 and the Adam as volumes: those of the machines' makers, from MAME's
///  software lists in the plans repository, and new ones.
/// </summary>
[TestClass]
public class HomeComputerCpmDiskTests
{
    /// <summary>
    ///  A new disk has CP/M's directory and all of its room, takes files and gives them back, and lets go of what it
    ///  had when they are deleted.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="system">Its file system's name.</param>
    /// <param name="free">The free blocks of a new one.</param>
    [TestMethod]
    [DataRow("cpm-c64", "CP/M (Commodore 64)", 134)]
    [DataRow("cpm-c128", "CP/M (C128)", 168)]
    [DataRow("cpm-c128-ds", "CP/M (C128)", 168)]
    [DataRow("cpm-c128-1581", "CP/M (C128)", 395)]
    [DataRow("cpm-adam", "CP/M (Adam)", 145)]
    public void ANewDiskTakesFiles(string kind, string system, int free)
    {
        NewImageKind made = NewImage.Kinds.Single(one => one.Id == kind);
        byte[] big = [.. Enumerable.Range(0, 70_000).Select(index => (byte)(index * 7 / 3))];
        foreach (string extension in made.Extensions)
        {
            byte[] image = NewImage.Create(made, extension);
            byte[] blank = image;
            IEditableVolume volume = Volume(image, extension);
            volume.FileSystem.Should().Be(system);
            volume.Space?.Free.Should().Be(extension == ".ddp" ? 241 : free);

            image = volume.Write("BIG.BIN", big);
            image = Volume(image, extension).Write("3:NOTE.TXT", "HELLO"u8);
            image = Volume(image, extension).Rename("BIG.BIN", "LARGE.BIN");
            volume = Volume(image, extension);
            volume.List().Select(file => file.Path).Should().Equal("LARGE.BIN", "3:NOTE.TXT");
            volume.Read("LARGE.BIN").AsSpan(0, big.Length).SequenceEqual(big).Should().BeTrue();
            volume.Problems.Should().BeEmpty();
            Unclaimed(volume).Should().Be(volume.Space?.Free);

            image = volume.Delete("LARGE.BIN");
            image = Volume(image, extension).Delete("3:NOTE.TXT");
            Volume(image, extension).Space.Should().Be(Volume(blank, extension).Space);

            ImageFormatter.Kinds(blank, extension)[0].Id.Should().Be(kind);
            Volume(ImageFormatter.Format(image, extension), extension).List().Should().BeEmpty();
        }
    }

    /// <summary>
    ///  The Commodore 128's disks, of one side, two and a 1581's, list CP/M's files, which all read; a text reads clean
    ///  through the sectors that the drive keeps.
    /// </summary>
    [TestMethod]
    public void The128sDisksRead()
    {
        IMediaVolume system = Volume(C128CpmTests.Image("cpm.system.622-580745.d64"), "d64");
        system.FileSystem.Should().Be("CP/M (C128)");
        system.List().Select(file => file.Name).Should().Contain(["CPM+.SYS", "CCP.COM", "HELP.HLP"]);
        AllRead(system);

        // As its SHOW says on the machine.
        IMediaVolume utilities = Volume(C128CpmTests.Image("cpm.utilities.d64"), "d64");
        utilities.Space?.Free.Should().Be(11);
        AllRead(utilities);

        IMediaVolume two = Volume(Real("c128-media", "c128_flop", "cpm.zip", "cpmplus3/cpmplus3.d71"), "d71");
        two.FileSystem.Should().Be("CP/M (C128)");
        AllRead(two);

        IReadOnlyList<IMediaVolume> volumes = MediaRecognizer.Read(Real("c128-media", "c128_flop", "cpm1581.zip", "cpm.622-5002336.d81"), "d81")[0].Volumes;
        volumes.Select(volume => volume.FileSystem).Should().Equal("CP/M (C128)", "Commodore 1581 DOS");
        AllRead(volumes[0]);
        string source = Encoding.ASCII.GetString(volumes[0].Read(volumes[0].List().Single(file => file.Name == "CXDISK.ASM").Path));
        source.TrimEnd('\x1A').All(character => character is >= ' ' and < '\x7F' or '\r' or '\n' or '\t' or '\f').Should().BeTrue();
        source.Should().Contain("dpb$1581:");
    }

    /// <summary>
    ///  The Commodore 64's disk lists CP/M's files, and as another volume the program that loads it. A new disk takes its
    ///  system: the tracks and that directory.
    /// </summary>
    [TestMethod]
    public void The64sDiskReads()
    {
        byte[] image = Real("c64-media", "c64_flop", "cpm.zip", "cpm.d64");
        IReadOnlyList<IMediaVolume> volumes = MediaRecognizer.Read(image, "d64")[0].Volumes;
        volumes.Select(volume => volume.FileSystem).Should().Equal("CP/M (Commodore 64)", "Commodore DOS 2");
        volumes[0].List().Select(file => file.Name).Should().Contain(["STAT.COM", "PIP.COM", "DDT.COM"]);
        AllRead(volumes[0]);
        volumes[1].List().Select(file => file.Name).Should().Equal("CPM");

        byte[] made = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-c64"), ".d64", system: volumes[0]);
        made.AsSpan(0, 2 * 21 * 256).SequenceEqual(image.AsSpan(0, 2 * 21 * 256)).Should().BeFalse("the sectors CP/M does not use are not copied");
        MediaRecognizer.Read(made, "d64")[0].Volumes[1].Read("CPM").Should().Equal(volumes[1].Read("CPM"));
        ((ISystemVolume)MediaRecognizer.Read(made, "d64")[0].Volumes[0]).SystemFiles.Should().BeEmpty();
    }

    /// <summary>
    ///  The Adam's CP/M disk lists its files, which all read.
    /// </summary>
    [TestMethod]
    public void TheAdamsDiskReads()
    {
        IMediaVolume volume = Volume(Real("coleco-media", "adam_flop", "cpm.zip", "cpma/"), "dsk");
        volume.FileSystem.Should().Be("CP/M (Adam)");
        volume.List().Select(file => file.Name).Should().Contain(["STAT.COM", "PIP.COM"]);
        AllRead(volume);
    }

    /// <summary>
    ///  CP/M Plus's label, times and passwords are no files. A file's time shows, a new file has none, and a file's
    ///  password goes with its name and when it is deleted.
    /// </summary>
    [TestMethod]
    public void PlussOwnEntriesAreNoFiles()
    {
        NewImageKind made = NewImage.Kinds.Single(kind => kind.Id == "cpm-c128-1581");
        byte[] image = Volume(NewImage.Create(made, ".d81"), "d81").Write("ONE.TXT", "1"u8);

        // The label in the second entry, a password of the file in the third, and the first's time in the fourth.
        Span<byte> directory = image.AsSpan(0, 128);
        "CLABEL     "u8.CopyTo(directory[33..]);
        directory[32] = 0x20;
        directory.Slice(44, 20).Clear();
        directory[64] = 16;
        "ONE     TXT"u8.CopyTo(directory[65..]);
        directory[76..96].Fill(0xC3);
        directory[96..].Clear();
        directory[96] = 0x21;
        BinaryPrimitives.WriteUInt16LittleEndian(directory[101..], 2899);
        directory[103] = 0x17;
        directory[104] = 0x45;

        IEditableVolume volume = Volume(image, "d81");
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        file.Modified.Should().Be(new DateTime(1985, 12, 8, 17, 45, 0));
        volume.Space?.Free.Should().Be(394);

        byte[] renamed = volume.Rename("ONE.TXT", "2:TWO.TXT");
        renamed[64].Should().Be(18);
        Encoding.ASCII.GetString(renamed, 65, 11).Should().Be("TWO     TXT");
        Volume(renamed, "d81").List().Should().ContainSingle().Which.Modified.Should().Be(file.Modified);

        // The same name again, and other contents, keep it.
        volume.Rename("ONE.TXT", "one.txt")[64].Should().Be(16);
        volume.Write("ONE.TXT", "NEW"u8, overwrite: true)[64].Should().Be(16);

        byte[] deleted = volume.Delete("ONE.TXT");
        deleted[0].Should().Be(0xE5);
        deleted[64].Should().Be(0xE5);
        deleted[32].Should().Be(0x20);
        Volume(deleted, "d81").Write("NEW.TXT", "2"u8);
        Volume(Volume(deleted, "d81").Write("NEW.TXT", "2"u8), "d81").List()[0].Modified.Should().BeNull();
    }

    /// <summary>
    ///  A deleted file of several entries comes back though its password's entry was deleted with it.
    /// </summary>
    [TestMethod]
    public void AFileThatHadAPasswordComesBack()
    {
        byte[] big = [.. Enumerable.Range(0, 40_000).Select(index => (byte)(index / 5))];
        byte[] image = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-c128-1581"), ".d81");
        image = Volume(image, "d81").Write("BIG.BIN", big);
        Span<byte> password = image.AsSpan(4 * 32, 32);
        password.Clear();
        password[0] = 16;
        "BIG     BIN"u8.CopyTo(password[1..]);
        password[12] = 0x80;
        password[16..24].Fill(0x41);

        IRecoverableVolume volume = (IRecoverableVolume)Volume(Volume(image, "d81").Delete("BIG.BIN"), "d81");
        DeletedFile file = volume.Deleted().Should().ContainSingle().Subject;
        Volume(volume.Recover(file), "d81").Read("BIG.BIN").AsSpan(0, big.Length).SequenceEqual(big).Should().BeTrue();
    }

    /// <summary>
    ///  A file in a sector that a D64's error codes mark says so, and a new file does not go there.
    /// </summary>
    [TestMethod]
    public void ADamagedSectorIsNotGivenAway()
    {
        byte[] image = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-c128"), ".d64");
        image = Volume(image, "d64").Write("ONE.BIN", new byte[1024]);
        byte[] codes = [.. Enumerable.Repeat((byte)1, 683)];

        // Block 2's first sector and block 3's: the ninth and thirteenth of CP/M's, after the two of track 1 that it skips.
        codes[(8 + 2) * 5 % 21] = 5;
        codes[(12 + 2) * 5 % 21] = 5;
        IEditableVolume volume = Volume([.. image, .. codes], "d64");
        volume.List()[0].Problem.Should().Contain("did not read");
        volume = Volume(volume.Write("TWO.BIN", new byte[2048]), "d64");
        volume.List()[1].Problem.Should().BeNull();
        Volume(image, "d64").List()[0].Problem.Should().BeNull();
    }

    /// <summary>
    ///  A Commodore disk that the 128 starts from has the same mark, and stays its DOS's.
    /// </summary>
    [TestMethod]
    public void ACommodoreDiskThatStartsIsNotCpms()
    {
        byte[] image = CbmDosDisk.Format("GAME", "AB").ToD64();
        "CBM"u8.CopyTo(image);
        MediaRecognizer.Read(image, "d64")[0].Volumes.Should().ContainSingle().Which.FileSystem.Should().Be("Commodore DOS 2");
    }

    private static IEditableVolume Volume(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes[0].Should().BeAssignableTo<IEditableVolume>().Subject;

    private static void AllRead(IMediaVolume volume)
    {
        volume.Problems.Should().BeEmpty();
        volume.List().Should().AllSatisfy(file => file.Problem.Should().BeNull());
        ((ISectorVolume)volume).Map().Sectors.Should().NotContain(sector => sector.Files.Count > 1);
    }

    // The blocks of a map that no file or system has.
    private static int Unclaimed(IEditableVolume volume) =>
        ((ISectorVolume)volume).Map().Sectors.Count(sector => sector.Kind == SectorKind.Free) * CpmDisk.RecordSize / (volume.Space?.UnitBytes ?? 1);

    private static byte[] Real(string media, string list, string zip, string entry)
    {
        string path = Path.Join(ExternalTestData.Root, media, "extract", list, list, zip);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        using ZipArchive archive = ZipFile.OpenRead(path);
        ZipArchiveEntry found = archive.Entries.Single(one => one.FullName.StartsWith(entry, StringComparison.Ordinal) && one.Length != 0);
        using Stream stream = found.Open();
        using MemoryStream bytes = new();
        stream.CopyTo(bytes);
        return bytes.ToArray();
    }
}
