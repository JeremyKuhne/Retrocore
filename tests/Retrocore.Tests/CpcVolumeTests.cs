// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Amstrad CPC's disks as volumes, in its three formats, and what the Desktop types to start one. The disks are made
///  here.
/// </summary>
[TestClass]
public sealed class CpcVolumeTests
{
    private const int Tracks = 40;

    /// <summary>
    ///  Each format is a volume whose files change, on each side of the disk, and only the sectors that a change needs
    ///  differ in the image.
    /// </summary>
    /// <param name="first">The first sector's number.</param>
    /// <param name="count">The sectors on a track.</param>
    /// <param name="name">The format.</param>
    /// <param name="blocks">The disk's blocks.</param>
    /// <param name="reserved">The system's tracks.</param>
    [TestMethod]
    [DataRow(0xC1, 9, "data", 180, 0)]
    [DataRow(0x41, 9, "system", 171, 2)]
    [DataRow(1, 8, "IBM", 156, 1)]
    public void EachFormatIsAVolume(int first, int count, string name, int blocks, int reserved)
    {
        byte[] image = CpcDskFormat.Encode(Blank(first, count, sides: 2)).Bytes;
        byte[] contents = [.. Enumerable.Range(0, 20 * 1024).Select(index => (byte)(index * 11))];
        byte[] changed = Changing(Volumes(image)[1]).Write("GAME.BIN", contents);
        changed = Changing(Volumes(changed)[1]).Write("3:OTHER", [1]);
        changed.Should().HaveCount(image.Length);

        List<IMediaVolume> sides = Volumes(changed);
        sides.Should().HaveCount(2).And.OnlyContain(side => side.FileSystem == $"CP/M (Amstrad CPC {name})");
        sides[0].List().Should().BeEmpty();
        sides[1].List().Select(file => file.Path).Should().Equal("GAME.BIN", "3:OTHER");
        sides[1].Read("GAME.BIN").Should().Equal(contents);
        sides[0].Space.Should().Be(new VolumeSpace(blocks - 2, blocks, 1024, "blocks"));
        sides[1].Space?.Free.Should().Be(blocks - 2 - 21);

        // The first block after the directory's two is on the directory's track.
        FloppyDisk disk = CpcDskFormat.Read(changed);
        disk.Track(reserved, 1).Single(sector => sector.Sector == first + 4).Data.ToArray().Should().Equal(contents[..512]);
        Changing(sides[1]).Delete("GAME.BIN").Should().NotEqual(changed);
        CpcDskFormat.Read(Changing(Volumes(Changing(sides[1]).Delete("GAME.BIN"))[1]).Delete("3:OTHER")).Track(0, 0)[0].Data.ToArray()
            .Should().OnlyContain(value => value == 0xE5);
    }

    /// <summary>
    ///  A directory with a drawing in it, or a block the disk doesn't have, lists the files it has and is only read; one
    ///  with nothing else is no volume.
    /// </summary>
    [TestMethod]
    public void OddDirectoriesAreOnlyRead()
    {
        byte[] image = Changing(Volumes(CpcDskFormat.Encode(Blank(0xC1, 9)).Bytes)[0]).Write("DISC.BIN", [1, 2, 3]);
        byte[] drawing = [0, 4, 0, 0x1C, 0, 0, 0, 0x15, 0, 0, 0, 6, .. new byte[20]];
        byte[] odd = Changed(image, 1, drawing);
        IMediaVolume volume = Volumes(odd).Should().ContainSingle().Subject;
        volume.List().Should().ContainSingle().Which.Name.Should().Be("DISC.BIN");
        volume.Read("DISC.BIN")[..3].Should().Equal(1, 2, 3);
        volume.Should().NotBeAssignableTo<IEditableVolume>();
        Volumes(Changed(image, 1, [0, .. "FAR     BIN"u8, 0, 0, 0, 8, 180, .. new byte[15]]))[0].List().Should().ContainSingle();
        Volumes(Changed(Changed(image, 0, drawing), 1, drawing)).Should().BeEmpty();

        static byte[] Changed(byte[] image, int entry, byte[] bytes)
        {
            FloppyDisk disk = CpcDskFormat.Read(image);
            FloppySector sector = disk.Track(0, 0)[0];
            byte[] data = sector.Data.ToArray();
            bytes.CopyTo(data, entry * 32);
            disk.Write(sector, data, sector.DataAddressMark);
            return CpcDskFormat.Patch(disk, image);
        }
    }

    /// <summary>
    ///  A protected disk's odd tracks don't hide its files: one in a sector that is missing or doesn't read has a
    ///  problem, a new file goes elsewhere, and what the image has of the protection stays.
    /// </summary>
    [TestMethod]
    public void ProtectedDisksKeepTheirSectors()
    {
        FloppyDisk disk = new();
        for (int track = 0; track < Tracks; track++)
        {
            for (int sector = 0; sector < 9; sector++)
            {
                if (track == 1 && sector > 5) { continue; }
                byte[] data = [.. Enumerable.Repeat((byte)0xE5, 512)];
                bool isOdd = track == 0 && sector == 8;
                disk.Add(track, 0, new((byte)track, 0, (byte)(0xC1 + sector), data, doubleDensity: true, 0xFB)
                {
                    CrcError = isOdd,
                    RandomBits = isOdd ? data : []
                });
            }
        }

        // Track 0's sectors 5 to 9 are blocks 2 and 3 and half of 4, whose other half is on track 1.
        byte[] image = CpcDskFormat.Encode(disk).Bytes;
        IMediaVolume volume = Volumes(image)[0];
        byte[] changed = Changing(volume).Write("LONG", new byte[8 * 1024]);
        FloppyDisk written = CpcDskFormat.Read(changed);
        written.Track(0, 0)[8].RandomBits.ToArray().Should().Equal(disk.Track(0, 0)[8].RandomBits.ToArray());
        written.Track(0, 0)[8].CrcError.Should().BeTrue();
        Volumes(changed)[0].List().Should().ContainSingle().Which.Problem.Should().BeNull();
        Volumes(changed)[0].Read("LONG").Should().Equal(new byte[8 * 1024]);

        written.Write(written.Track(0, 0)[8], new byte[512], 0xFB);
        Action patch = () => CpcDskFormat.Patch(written, changed);
        patch.Should().Throw<InvalidDataException>().WithMessage("Sector 201 of track 0 is a copy protection's*");
    }

    /// <summary>
    ///  The Desktop starts a disk by its name DISC or DISK, or its one program that the catalog shows, BASIC's before one
    ///  without a type and that before a binary one, and CP/M by its commands; and leaves the rest to the person.
    /// </summary>
    /// <param name="first">The first sector's number.</param>
    /// <param name="files">The files, a hidden one's name after a minus sign.</param>
    /// <param name="typed">What is typed, or null for nothing.</param>
    [TestMethod]
    [DataRow(0xC1, "CODE.BIN DISC.BAS OTHER.BAS", "RUN\"DISC\"")]
    [DataRow(0xC1, "-DISK.BIN OTHER.BAS", "RUN\"DISK\"")]
    [DataRow(0xC1, "GAME.BIN GAME.BAS -LOADER.BAS A", "RUN\"GAME.BAS\"")]
    [DataRow(0xC1, "GAME GAME.BIN", "RUN\"GAME\"")]
    [DataRow(0xC1, "GAME.BIN GAME.SCR", "RUN\"GAME.BIN\"")]
    [DataRow(0xC1, "GAME.BAS HELP.BAS", null)]
    [DataRow(0xC1, "3:GAME.BAS", null)]
    [DataRow(0xC1, "PIP.COM", null)]
    [DataRow(0xC1, "", null)]
    [DataRow(0x41, "PIP.COM DISC.BAS", "|CPM")]
    [DataRow(0x41, "C10CPM3.EMS", "|CPM")]
    [DataRow(0x41, "GAME.BIN", "RUN\"GAME.BIN\"")]
    public void TheDesktopChoosesAProgram(int first, string files, string? typed)
    {
        FloppyDisk disk = Blank(first, 9);
        byte[] image = CpcDskFormat.Encode(disk).Bytes;
        string[] names = files.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        foreach (string name in names) { image = Changing(Volumes(image)[0]).Write(name.TrimStart('-'), [1]); }

        // A hidden file's bit is in its type's second character.
        disk = CpcDskFormat.Read(image);
        FloppySector directory = disk.Track(first == 0x41 ? 2 : 0, 0)[0];
        byte[] entries = directory.Data.ToArray();
        for (int index = 0; index < names.Length; index++)
        {
            if (names[index][0] == '-') { entries[(index * 32) + 10] |= 0x80; }
        }

        disk.Write(directory, entries, directory.DataAddressMark);
        string path = Path.Join(Path.GetTempPath(), $"{Path.GetRandomFileName()}.dsk");
        File.WriteAllBytes(path, CpcDskFormat.Patch(disk, image));
        try
        {
            StartFileChoice choice = StartFile.Best(path) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be("cpc6128");
            LoadScript? script = LoadScript.For(choice.Machine, choice.Kind, path);
            script?.Command.Should().Be(typed);
            (script is null).Should().Be(typed is null);
            script?.Steps.Should().Equal(new LoadStep("Ready", $"{typed}\n"));
        }
        finally
        {
            File.Delete(path);
        }
    }

    private static IEditableVolume Changing(IMediaVolume volume) => volume.Should().BeAssignableTo<IEditableVolume>().Subject;

    private static List<IMediaVolume> Volumes(byte[] image)
    {
        MediaReading reading = MediaRecognizer.Read(image, ".dsk")[0];
        reading.Format.Should().Be(CpcDskFormat.Name);
        return [.. reading.Volumes];
    }

    private static FloppyDisk Blank(int first, int count, int sides = 1)
    {
        FloppyDisk disk = new();
        for (int track = 0; track < Tracks; track++)
        {
            for (int side = 0; side < sides; side++)
            {
                for (int sector = 0; sector < count; sector++)
                {
                    byte[] data = [.. Enumerable.Repeat((byte)0xE5, 512)];
                    disk.Add(track, side, new((byte)track, (byte)side, (byte)(first + sector), data, doubleDensity: true, 0xFB));
                }
            }
        }

        return disk;
    }
}
