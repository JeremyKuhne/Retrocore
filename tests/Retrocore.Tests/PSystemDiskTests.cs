// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of the p-System's disks for the TI-99/4A, whose words have their most significant byte first, and of Apple
///  Pascal's on 3.5-inch disks.
/// </summary>
[TestClass]
public sealed class PSystemDiskTests
{
    private const int BlockSize = 512;
    private const int Directory = 2 * BlockSize;

    /// <summary>
    ///  A new disk is what the Filer's Z(ero leaves: TI's own index, whose one file has every sector, and an empty volume.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="blocks">How many blocks it has.</param>
    [TestMethod]
    [DataRow("ti99-pascal", 180)]
    [DataRow("ti99-pascal-ds", 360)]
    public void ANewDiskIsAlsoOneOfTisOwn(string kind, int blocks)
    {
        byte[] image = Create(kind, "WORK");
        image.Length.Should().Be(blocks * BlockSize);
        IReadOnlyList<IMediaVolume> volumes = MediaRecognizer.Read(image, ".dsk")[0].Volumes;
        volumes.Select(volume => (volume.FileSystem, volume.Name)).Should().Equal(
            ("UCSD p-System", "WORK"),
            ("TI-99/4A disk", "WORK"));

        volumes[0].List().Should().BeEmpty();
        volumes[0].Space?.Free.Should().Be(blocks - 6);
        MediaFile holder = volumes[1].List().Should().ContainSingle().Which;
        (holder.Name, holder.Type, holder.Sectors).Should().Be(("PASCAL", "DIS/FIX 128", (blocks * 2) - 2));
        volumes[1].Space?.Free.Should().Be(0);

        // The header, as the Filer writes it.
        Words(image, Directory, 2).Should().Equal(0, 6);
        Words(image, Directory + 14, 2).Should().Equal(blocks, 0);
        ImageFormatter.Kinds(image, ".dsk")[0].Id.Should().Be(kind);
    }

    /// <summary>
    ///  Files go on and come off, with their entries' words in the TI's order and nothing of TI's own changed.
    /// </summary>
    [TestMethod]
    public void ChangesReadBack()
    {
        byte[] image = Create("ti99-pascal", "WORK");
        byte[] text = PascalTextFile.Write("PROGRAM X;\nBEGIN\nEND.\n");
        byte[] changed = Open(image).Write("x.text", text);
        changed = Open(changed).Write("X.CODE", new byte[700]);
        changed[..Directory].Should().Equal(image[..Directory]);

        // The first block, the block after the last, the kind, and the bytes in the last block.
        Words(changed, Directory + 26, 3).Should().Equal(6, 10, 3);
        Words(changed, Directory + 26 + 22, 1).Should().Equal(512);
        Words(changed, Directory + 52, 3).Should().Equal(10, 12, 2);
        Words(changed, Directory + 52 + 22, 1).Should().Equal(700 - 512);

        IEditableVolume volume = Open(changed);
        volume.List().Select(file => (file.Name, file.Type, file.Length)).Should().Equal(
            ("X.TEXT", "Text", 2048),
            ("X.CODE", "Code", 700));

        volume.List()[0].Modified.Should().BeWithin(TimeSpan.FromDays(1.1)).Before(DateTime.Now);
        volume.Read("X.TEXT").Should().Equal(text);
        FilePreview.IsPascalText(volume.FileSystem, volume.List()[0]).Should().BeTrue();
        TextConversion.FamilyOf(volume.FileSystem).Should().Be(TextFamily.Pascal);

        changed = Open(Open(changed).Rename("X.TEXT", "NOTES")).Delete("X.CODE");
        Open(changed).List().Select(file => (file.Name, file.Type)).Should().Equal(("NOTES", "Text"));
        Words(changed, Directory + 16, 1).Should().Equal(1);
    }

    /// <summary>
    ///  A volume with a duplicate of its directory keeps both alike, and puts no file on it.
    /// </summary>
    [TestMethod]
    public void TheDuplicateDirectoryFollows()
    {
        byte[] image = Create("ti99-pascal", "WORK");
        image[Directory + 3] = 10;
        IEditableVolume volume = Open(image);
        volume.Space?.Free.Should().Be(170);
        byte[] changed = volume.Write("A", [1]);
        changed = Open(changed).Write("B", [2]);
        Words(changed, Directory + 26, 2).Should().Equal(10, 11);
        changed.AsSpan(Directory, 4 * BlockSize).SequenceEqual(changed.AsSpan(6 * BlockSize, 4 * BlockSize)).Should().BeTrue();
        ISectorVolume sectors = (ISectorVolume)Open(changed);
        IReadOnlyList<SectorUse> map = sectors.Map().Sectors;
        map[9].Kind.Should().Be(SectorKind.Directory);
        map[10].Kind.Should().Be(SectorKind.Used);
        map[12].Kind.Should().Be(SectorKind.Free);
    }

    /// <summary>
    ///  Names are the ones that the Filer's manual allows, no Apple's system goes on, and a damaged directory is told.
    /// </summary>
    [TestMethod]
    public void RefusesWhatTheFilerDoes()
    {
        byte[] image = Open(Create("ti99-pascal", "WORK")).Write("A-B/C\\D_E.F9", [1]);
        IEditableVolume volume = Open(image);
        foreach (string name in (string[])["", "A B", "A+B", "A=", "$", "A[3]", "SIXTEENLETTERS.X"])
        {
            volume.Invoking(there => there.Write(name, [1])).Should().Throw<ArgumentException>().WithMessage("*not a Pascal name*");
        }

        ISystemVolume system = (ISystemVolume)volume;
        system.SystemFiles.Should().BeEmpty();
        system.Invoking(there => there.CopyBoot(volume)).Should().Throw<ArgumentException>();
        NewImageKind kind = Kind("ti99-pascal");
        FluentActions.Invoking(() => NewImage.Create(kind, ".dsk", system: volume)).Should().Throw<ArgumentException>()
            .WithMessage("*P-Code card*");

        // The file says that it ends past the disk.
        image[Directory + 26 + 3] = 200;
        volume = Open(image);
        volume.Problems.Should().ContainSingle();
        volume.Invoking(there => there.Write("B", [1])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Once TI's own file no longer keeps the volume's sectors, the volume is second and is not changed, as TI's files
    ///  can be in them.
    /// </summary>
    [TestMethod]
    public void AVolumeThatTiFreedIsNotChanged()
    {
        byte[] image = Open(Create("ti99-pascal", "WORK")).Write("A", [1]);
        IEditableVolume own = (IEditableVolume)MediaRecognizer.Read(image, ".dsk")[0].Volumes[1];
        image = ((IEditableVolume)MediaRecognizer.Read(own.Delete("PASCAL"), ".dsk")[0].Volumes[0]).Write("GAME", new byte[1000]);
        IReadOnlyList<IMediaVolume> volumes = MediaRecognizer.Read(image, ".dsk")[0].Volumes;
        volumes.Select(volume => volume.FileSystem).Should().Equal("TI-99/4A disk", "UCSD p-System");
        volumes[1].Read("A").Should().Equal(1);
        volumes[1].Problems.Should().ContainSingle().Which.Should().Contain("PASCAL");
        IEditableVolume pascal = (IEditableVolume)volumes[1];
        pascal.Invoking(there => there.Write("B", [1])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A 3.5-inch disk of Apple Pascal reads and changes in each of its formats.
    /// </summary>
    /// <param name="extension">The format.</param>
    [TestMethod]
    [DataRow(".po")]
    [DataRow(".2mg")]
    [DataRow(".woz")]
    public void ApplePascalUsesA35InchDisk(string extension)
    {
        byte[] image = Create("pascal-35", "BIG", extension);
        IEditableVolume volume = Open(image, extension);
        (volume.FileSystem, volume.Name, volume.Space?.Free).Should().Be(("Apple Pascal", "BIG", 1594));
        byte[] data = new byte[300 * BlockSize];
        data.AsSpan().Fill(0x5A);
        volume = Open(volume.Write("LONG.DATA", data), extension);
        volume.Read("LONG.DATA").Should().Equal(data);
        ImageFormatter.Kinds(image, extension)[0].Id.Should().Be("pascal-35");

        // A 5.25-inch disk's boot is not this one's.
        IMediaVolume small = MediaRecognizer.Read(PascalVolume.Format("A", proDosOrder: true), ".po")[0].Volumes[0];
        ((ISystemVolume)volume).Invoking(there => there.CopyBoot(small)).Should().Throw<ArgumentException>();
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.First(kind => kind.Id == id);

    private static byte[] Create(string kind, string name, string extension = ".dsk") => NewImage.Create(Kind(kind), extension, name);

    private static IEditableVolume Open(byte[] image, string extension = ".dsk") =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];

    private static int[] Words(byte[] image, int offset, int count) =>
        [.. Enumerable.Range(0, count).Select(index => (int)BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(offset + (index * 2))))];
}
