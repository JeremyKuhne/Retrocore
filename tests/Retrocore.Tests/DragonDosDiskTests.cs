// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files of the Dragon's DragonDOS disks, which DragonDOS on the emulated machine then uses.
/// </summary>
[TestClass]
public sealed class DragonDosDiskTests
{
    /// <summary>
    ///  Files are written until the disk is full, read back, deleted and recovered, and nothing is ever wrong with it.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="sectors">The sectors that it has for files.</param>
    [TestMethod]
    [DataRow("dragondos", ".vdk", 684)]
    [DataRow("dragondos", ".dsk", 684)]
    [DataRow("dragondos-360", ".dsk", 1404)]
    [DataRow("dragondos-360", ".dmk", 1404)]
    [DataRow("dragondos-720", ".vdk", 2844)]
    public void FilesFillTheDisk(string id, string extension, int sectors)
    {
        IRecoverableVolume volume = Blank(id, extension);
        volume.FileSystem.Should().Be("DragonDOS");
        volume.Space.Should().Be(new VolumeSpace(sectors, sectors, 256, "sectors"));
        byte[] large = Bytes(600 * 256);
        volume = Open(volume.Write("LARGE.BIN", large), extension);
        volume = Open(volume.Write("EMPTY", []), extension);
        byte[] rest = Bytes(((sectors - 600) * 256) - 100);
        volume.Invoking(each => each.Write("REST", Bytes(((sectors - 600) * 256) + 1))).Should().Throw<IOException>().WithMessage("*full*");
        volume = Open(volume.Write("rest/dat", rest), extension);
        volume.Space?.Free.Should().Be(0);
        volume.List().Select(file => file.Name).Should().Equal("LARGE.BIN", "EMPTY", "REST.DAT");
        volume.Read("LARGE.BIN").Should().Equal(large);
        volume.Read("EMPTY").Should().BeEmpty();
        volume.Read("REST.DAT").Should().Equal(rest);
        volume.Map().Sectors.Count(use => use.Files.Count != 0).Should().Be(sectors);

        volume = Open(volume.Delete("REST.DAT"), extension);
        volume.Space?.Free.Should().Be(sectors - 600);
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        deleted.Length.Should().Be(rest.Length);
        volume = Open(volume.Recover(deleted), extension);
        volume.Read("REST.DAT").Should().Equal(rest);
    }

    /// <summary>
    ///  A file in more pieces than its entry has room for goes on in others, and comes back whole when it was deleted.
    /// </summary>
    [TestMethod]
    public void AFileInPiecesHasMoreEntries()
    {
        IRecoverableVolume volume = Blank("dragondos", ".vdk");
        for (int number = 0; number < 100; number++) { volume = Reopen(volume.Write($"F{number}", Bytes(256))); }
        volume = Reopen(volume.Write("FILL", Bytes(584 * 256)));
        for (int number = 0; number < 100; number += 2) { volume = Reopen(volume.Delete($"F{number}")); }
        byte[] pieces = Bytes((20 * 256) + 7);
        volume = Reopen(volume.Write("PIECES", pieces));
        volume.Read("PIECES").Should().Equal(pieces);
        volume.Space?.Free.Should().Be(29);

        volume = Reopen(volume.SetLocked("PIECES", locked: true));
        volume.List().Single(file => file.Locked).Name.Should().Be("PIECES");
        volume.Invoking(each => each.Delete("PIECES")).Should().Throw<IOException>().WithMessage("*locked*");
        volume = Reopen(volume.SetLocked("PIECES", locked: false));
        volume = Reopen(volume.Rename("PIECES", "WHOLE.X"));
        volume = Reopen(volume.Delete("WHOLE.X"));
        DeletedFile deleted = volume.Deleted().Single(file => file.Name == "WHOLE.X");
        deleted.Doubt.Should().Contain("looks as if");
        volume = Reopen(volume.Recover(deleted, "BACK"));
        volume.Read("BACK").Should().Equal(pieces);
    }

    /// <summary>
    ///  DragonDOS reads only the first 128 entries rightly, so no more are used.
    /// </summary>
    [TestMethod]
    public void TheDirectoryHolds128Files()
    {
        IRecoverableVolume volume = Blank("dragondos", ".vdk");
        for (int number = 0; number < 128; number++) { volume = Reopen(volume.Write($"F{number}", [1])); }
        volume.Invoking(each => each.Write("MORE", [1])).Should().Throw<IOException>().WithMessage("*directory is full*");
        volume.List().Should().HaveCount(128);
    }

    /// <summary>
    ///  Names that DragonDOS would not take are refused, and another system's made one of its own.
    /// </summary>
    [TestMethod]
    public void OnlyNamesThatTheDosTakes()
    {
        IRecoverableVolume volume = Blank("dragondos", ".vdk");
        foreach (string name in (string[])["TOOLONGNAME", "A B", "A.LONG", "", "A_B"])
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>();
        }

        volume.FitName("Read_Me first.text", 1).Should().Be("READ-ME-.TEX");
        volume.Invoking(each => each.Write("A", [1], new() { Address = 0x1000 })).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", [1], new("machine"))).Should().Throw<ArgumentException>().WithMessage("*data*");
    }

    /// <summary>
    ///  A sector that did not read is not given to a file, and one of the directory's copy is not a file's.
    /// </summary>
    [TestMethod]
    public void ABadSectorIsNotUsed()
    {
        FloppyDisk disk = DmkFormat.Read(NewImage.Create(Kind("dragondos"), ".dmk"));
        FloppySector bad = disk.Track(0, 0).First(sector => sector.Sector == 2);
        disk.Write(bad, bad.Data, bad.DataAddressMark, crcError: true);
        IRecoverableVolume volume = Open(DmkFormat.Write(disk), ".dmk");
        volume = Open(volume.Write("A", Bytes(3 * 256)), ".dmk");
        volume.Map().Sectors[1].Files.Should().BeEmpty();
        volume.Read("A").Should().Equal(Bytes(3 * 256));
    }

    /// <summary>
    ///  A file that the Dragon renamed without a period keeps its extension of spaces when it is replaced, and an empty
    ///  one is edited as text.
    /// </summary>
    [TestMethod]
    public void AReplacedFileKeepsItsNameAsItIs()
    {
        const int Extension = 12 + (((20 * 18) + 2) * 256) + 9;
        byte[] image = Blank("dragondos", ".vdk").Write("NOTE", []);
        "   "u8.CopyTo(image.AsSpan(Extension));
        IRecoverableVolume volume = Reopen(image);
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        file.Name.Should().Be("NOTE");
        FileText.Open("DragonDOS", file, volume.Read("NOTE")).Text.Should().BeEmpty();
        image = volume.Write("NOTE", [1, 2, 3], overwrite: true);
        Reopen(image).Read("NOTE").Should().Equal(1, 2, 3);
        image.AsSpan(Extension, 3).ToArray().Should().Equal("   "u8.ToArray());
    }

    /// <summary>
    ///  Two files that go on in the same entry both read as they did when one gets its own copy, or is deleted.
    /// </summary>
    [TestMethod]
    public void ASharedEntryStaysTheOthers()
    {
        IRecoverableVolume volume = Blank("dragondos", ".vdk");
        for (int number = 0; number < 24; number++) { volume = Reopen(volume.Write($"F{number}", Bytes(256))); }
        volume = Reopen(volume.Write("FILL", Bytes(660 * 256)));
        for (int number = 0; number < 24; number += 2) { volume = Reopen(volume.Delete($"F{number}")); }
        byte[] pieces = Bytes(5 * 256);
        byte[] image = volume.Write("PIECES", pieces);

        // The directory's first entry again as its fifth, with another name.
        const int Entries = 12 + (((20 * 18) + 2) * 256);
        image.AsSpan(Entries, 25).CopyTo(image.AsSpan(Entries + (4 * 25)));
        image[Entries + (4 * 25) + 1] = (byte)'Q';
        IRecoverableVolume damaged = Read(image, ".vdk");
        damaged.Read("QIECES").Should().Equal(pieces);

        volume = Reopen(damaged.Write("QIECES", pieces, overwrite: true));
        volume.Read("PIECES").Should().Equal(pieces);
        volume.Read("QIECES").Should().Equal(pieces);
        volume = Reopen(damaged.Delete("PIECES"));
        volume.Read("QIECES").Should().Equal(pieces);
    }

    /// <summary>
    ///  A deleted file whose next entry another file has taken comes back only with a doubt.
    /// </summary>
    [TestMethod]
    public void ALostEndIsDoubted()
    {
        IRecoverableVolume volume = Blank("dragondos", ".vdk");
        for (int number = 0; number < 12; number++) { volume = Reopen(volume.Write($"F{number}", Bytes(256))); }
        volume = Reopen(volume.Write("FILL", Bytes(672 * 256)));
        for (int number = 0; number < 12; number += 2) { volume = Reopen(volume.Delete($"F{number}")); }
        volume = Reopen(volume.Write("PIECES", Bytes(5 * 256)));
        byte[] image = volume.Delete("PIECES");
        volume = Reopen(image);
        volume.Deleted().Single(file => file.Name == "PIECES").Doubt.Should().Contain("looks as if");

        // Its second entry, the directory's third, becomes another file's, with no sectors.
        Span<byte> entry = image.AsSpan(12 + (((20 * 18) + 2) * 256) + (2 * 25), 25);
        entry.Clear();
        entry[1] = (byte)'B';
        volume = Reopen(image);
        volume.Deleted().Single(file => file.Name == "PIECES").Doubt.Should().Contain("may have gone on");
    }

    /// <summary>
    ///  The track of the directory's copy is not a file's, even when what is there is no copy.
    /// </summary>
    [TestMethod]
    public void ADamagedCopyIsStillTheDirectorys()
    {
        const int Copy = 12 + (16 * 18 * 256);
        byte[] image = Blank("dragondos", ".vdk").Write("A", [1]);
        image.AsSpan(Copy, 256).Clear();
        IRecoverableVolume volume = Reopen(image);
        volume.Space.Should().Be(new VolumeSpace(683, 684, 256, "sectors"));
        volume.Map().Sectors[16 * 18].Kind.Should().Be(SectorKind.Directory);
    }

    /// <summary>
    ///  Bare sectors of two sides are read as such by their directory, without a header.
    /// </summary>
    [TestMethod]
    public void TwoSidesNeedNoHeader()
    {
        byte[] image = Blank("dragondos-360", ".dsk").Write("A", [1, 2, 3]);
        image.Length.Should().Be((40 * 36 * 256) + 2);
        IRecoverableVolume volume = Open(image[2..], ".dsk");
        volume.Read("A").Should().Equal(1, 2, 3);
        volume.Write("B", [4]).Length.Should().Be(40 * 36 * 256);
    }

    /// <summary>
    ///  A blank disk is the one that DragonDOS formats, and files written to it list, load and run there. What it saves,
    ///  protects and deletes reads back here, and a program converted from a listing is byte for byte the one it saves.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="format">What formats one.</param>
    [TestMethod]
    [DataRow("dragondos", "DSKINIT1")]
    [DataRow("dragondos-360", "DSKINIT1,2")]
    [DataRow("dragondos-720", "DSKINIT1,2,80")]
    [TestCategory("Integration")]
    public void DragonDosUsesTheDisk(string id, string format)
    {
        CocoMachine machine = Machine(out DragonDiskController controller);
        FloppyDisk formatted = new();
        controller.Drives[0].Insert(formatted, "own", "DMK");
        Run(machine, 3, format + "\r");
        Run(machine, 3);
        while (!Shown(machine).TrimEnd().EndsWith("OK", StringComparison.Ordinal)) { Run(machine, 1); }
        byte[] blank = NewImage.Create(Kind(id), ".vdk");
        VdkFormat.Encode(formatted).Bytes.Should().Equal(blank);

        // The converted program, and one in enough pieces for a second entry.
        const string Listing = "10 PRINT 6*7\r";
        byte[] converted = TextConversion.FromLocal("DragonDOS", "answer.bas", "10 PRINT 6*7\n"u8.ToArray())?.Contents ?? [];
        IRecoverableVolume volume = Open(blank, ".vdk");
        volume = Open(volume.Write("ANSWER.BAS", converted), ".vdk");
        volume = Open(volume.Write("DATA.DAT", Bytes(3000)), ".vdk");
        volume = Open(volume.SetLocked("DATA.DAT", locked: true), ".vdk");
        byte[] image = volume.Write("NOTE", "HELLO"u8);
        FloppyDisk disk = VdkFormat.Read(image);
        controller.Drives[0].Insert(disk, "work", "VDK");
        Run(machine, 1, "CLS\rDIR\r");
        Run(machine, 8);
        Shown(machine).Should().Contain("ANSWER  .BAS").And.Contain("DATA").And.Contain("NOTE")
            .And.Contain($"{Open(image, ".vdk").Space?.Free * 256} FREE");

        Run(machine, 1, "CLS\rRUN\"ANSWER\"\r");
        Run(machine, 6);
        Shown(machine).Should().Contain("\n 42");
        Run(machine, 1, "NEW\r" + Listing);
        Run(machine, 8, "SAVE\"OWN\"\r");

        // A name with no dot has an extension of spaces to KILL.
        Run(machine, 6, "KILL\"NOTE.\"\r");
        Run(machine, 6, "PROTECT ON\"OWN.BAS\"\r");
        Run(machine, 6, "RENAME\"ANSWER.BAS\"TO\"PLAIN\"\r");
        Run(machine, 6);
        volume = Open(VdkFormat.Encode(disk).Bytes, ".vdk");
        volume.List().Select(file => (file.Name, file.Type, file.Locked))
            .Should().Equal(("PLAIN", "BASIC", false), ("DATA.DAT", "data", true), ("OWN.BAS", "BASIC", true));

        volume.Read("OWN.BAS").Should().Equal(converted);
        volume.Deleted().Should().ContainSingle().Which.Name.Should().Be("NOTE");
        volume.Read("DATA.DAT").Should().Equal(Bytes(3000));
        MediaFile own = volume.List()[2];
        Encoding.UTF8.GetString(TextConversion.Readable(volume, own).Contents).Should().EndWith("\n10 PRINT 6*7\n");
    }

    private static CocoMachine Machine(out DragonDiskController controller)
    {
        controller = new(CocoTestRoms.DragonDos(superDos: false), CocoModel.Dragon64);
        CocoConfiguration configuration = new() { Model = CocoModel.Dragon64 };
        CocoMachine machine = new(configuration, CocoTestRoms.Dragon(CocoModel.Dragon64), controller);
        Run(machine, 3);
        return machine;
    }

    private static string Shown(CocoMachine machine) => string.Join('\n', machine.Bus.TextRows().Select(row => row.TrimEnd()));

    private static void Run(CocoMachine machine, double seconds, string type = "")
    {
        foreach (char character in type) { machine.Bus.Keyboard.Type((byte)character); }
        machine.Run((ulong)(seconds * machine.Configuration.Board.ClockHertz));
    }

    private static byte[] Bytes(int count) =>
        [.. Enumerable.Range(0, count).Select(value => (byte)((value * 7) + (value >> 8)))];

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static IRecoverableVolume Blank(string id, string extension) => Open(NewImage.Create(Kind(id), extension), extension);

    private static IRecoverableVolume Reopen(byte[] image) => Open(image, ".vdk");

    // Reads a disk that has nothing wrong with it.
    private static IRecoverableVolume Open(byte[] image, string extension)
    {
        IRecoverableVolume volume = Read(image, extension);
        VolumeCheck.Check(volume).Should().BeEmpty();
        return volume;
    }

    private static IRecoverableVolume Read(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject
            .Volumes.Should().ContainSingle().Subject
            .Should().BeAssignableTo<IRecoverableVolume>().Subject;
}
