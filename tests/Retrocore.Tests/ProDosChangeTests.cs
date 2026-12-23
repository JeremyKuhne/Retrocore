// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of <see cref="ProDosVolume"/>'s changes: through each format of image, against the directory format in the
///  <i>SOS Reference Manual</i>, chapter 5, and under the emulated ProDOS.
/// </summary>
[TestClass]
public sealed class ProDosChangeTests
{
    private const int RootBlock = 2;
    private const int EntrySize = 0x27;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  Each change reads back from an image in each format that takes them, and the original stays as it was.
    /// </summary>
    /// <param name="format">The format.</param>
    [TestMethod]
    [DataRow("DOS order")]
    [DataRow("ProDOS order")]
    [DataRow("2MG")]
    [DataRow("WOZ")]
    [DataRow("ProDOS blocks")]
    [DataRow("DiskCopy 4.2")]
    public void ChangesReadBack(string format)
    {
        byte[] blocks = MediaExplorerFixtures.ProDos(format is "ProDOS blocks" or "DiskCopy 4.2" ? 1600 : 280);
        byte[] image = format switch
        {
            "DOS order" => DosDisk.FromProDosOrder(blocks),
            "2MG" => TwoImg(blocks),
            "WOZ" => Woz(blocks),
            "DiskCopy 4.2" => DiskCopyImage.Create("WORK", blocks, new byte[1600 * 12], 0x24).ToImage(),
            _ => blocks
        };

        byte[] before = [.. image];
        IDirectoryVolume volume = Open(image, format);
        int free = Free(volume);
        byte[] data = [.. Enumerable.Range(0, 1000).Select(index => (byte)(index * 7))];

        IDirectoryVolume changed = Open(volume.MakeDirectory("GAMES"), format);
        changed = Open(changed.Write("games/maze", data, new("BIN", 0x4000)), format);
        MediaFile maze = changed.List("GAMES").Should().ContainSingle().Subject;
        maze.Modified.Should().BeWithin(TimeSpan.FromMinutes(5)).Before(DateTime.Now);
        maze.Should().Be(
            new MediaFile("MAZE", "GAMES/MAZE", "BIN", 1000, Address: 0x4000, Sectors: 3, TypeCode: 6, Modified: maze.Modified));

        changed.Read("GAMES/MAZE").Should().Equal(data);
        changed.Read("DIR/CHILD").Should().Equal("CHILD"u8.ToArray());
        Free(changed).Should().Be(free - 4);

        changed = Open(changed.Rename("GAMES/MAZE", "Maze.2"), format);
        changed = Open(changed.Rename("GAMES", "PLAY"), format);
        changed = Open(changed.SetLocked("PLAY/MAZE.2", locked: true), format);
        changed.List("PLAY").Should().ContainSingle().Which.Locked.Should().BeTrue();
        changed.Invoking(locked => locked.Delete("PLAY/MAZE.2")).Should().Throw<IOException>().WithMessage("*locked*");
        changed.Invoking(locked => locked.Rename("PLAY/MAZE.2", "X")).Should().Throw<IOException>().WithMessage("*locked*");
        changed.Invoking(locked => locked.Write("PLAY/MAZE.2", [1], overwrite: true)).Should().Throw<IOException>().WithMessage("*locked*");

        changed = Open(changed.SetLocked("PLAY/MAZE.2", locked: false), format);
        changed.Invoking(full => full.Delete("PLAY")).Should().Throw<IOException>().WithMessage("*not empty*");
        changed = Open(changed.Delete("PLAY/MAZE.2"), format);
        changed = Open(changed.Delete("PLAY"), format);
        changed.List().Should().Equal(volume.List());
        Free(changed).Should().Be(free);
        image.Should().Equal(before);
    }

    /// <summary>
    ///  A directory has the header and entry that ProDOS's own have, in the volume directory and in another directory's
    ///  second block; a rename changes both of its names, and a delete only frees its block and entry.
    /// </summary>
    [TestMethod]
    public void DirectoriesAreAsProDosMakesThem()
    {
        FixedClock clock = new(new(2026, 12, 22, 13, 45, 10, TimeSpan.Zero));
        ProDosVolume At(byte[] image) => ProDosVolume.Read(image, clock: clock);
        const string Date = "96352D0D";

        byte[] image = At(MediaExplorerFixtures.ProDos(280)).MakeDirectory("NEW");
        Span<byte> entry = Entry(image, RootBlock, 3);
        int key = entry[0x11];
        Convert.ToHexString(entry).Should().Be($"D34E4557{new string('0', 24)}0F{key:X2}000100000200{Date}0000E30000{Date}0200");
        MediaExplorerFixtures.Block(image, RootBlock)[4 + 0x21].Should().Be(3, "the volume directory counts it");
        Convert.ToHexString(Entry(image, key, 0)).Should().Be($"E34E4557{new string('0', 24)}7500000000000000{Date}0000E3270D0000020004" + "27");

        // The first block holds 12 files after the header, so the 13th entry begins the second, as its first.
        for (int file = 0; file < 12; file++) { image = At(image).Write($"NEW/F{file}", [1]); }
        image = At(image).MakeDirectory("NEW/INNER");
        int second = MediaExplorerFixtures.Block(image, key)[2];
        Span<byte> inner = Entry(image, second, 0);
        inner[0x25].Should().Be((byte)key, "an entry points to its directory's first block");
        Span<byte> header = Entry(image, inner[0x11], 0);
        header[0x23..0x27].ToArray().Should().Equal((byte)second, 0, 1, EntrySize);
        Entry(image, RootBlock, 3)[0x13].Should().Be(2, "the directory grew a block");

        image = At(image).Rename("NEW/INNER", "deeper");
        Entry(image, second, 0)[..7].ToArray().Should().Equal([0xD6, .. "DEEPER"u8]);
        Entry(image, Entry(image, second, 0)[0x11], 0)[..7].ToArray().Should().Equal([0xE6, .. "DEEPER"u8]);

        byte[] deleted = At(image).Delete("NEW/DEEPER");
        deleted[(second * 512) + 4].Should().Be(0);
        MediaExplorerFixtures.Block(deleted, key)[4 + 0x21].Should().Be(12);
        byte[] expected = [.. image];
        expected[(second * 512) + 4] = 0;
        MediaExplorerFixtures.Block(expected, key)[4 + 0x21] = 12;
        MediaExplorerFixtures.Mark(expected, Entry(image, second, 0)[0x11], free: true);
        deleted.Should().Equal(expected);
    }

    /// <summary>
    ///  A rename gives up the letters' case that GS/OS keeps for the old name, and a change marks a file for backup.
    /// </summary>
    [TestMethod]
    public void ChangesKeepNoneOfTheOldName()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> entry = Entry(image, RootBlock, 2);
        (entry[0x1C], entry[0x1D]) = (0x00, 0xE0);
        entry[0x1E] = 0xC3;
        byte[] renamed = ProDosVolume.Read(image).Rename("OLD", "N");
        entry = Entry(renamed, RootBlock, 2);
        entry[..4].ToArray().Should().Equal([0x11, (byte)'N', 0, 0]);
        entry[0x1C..0x1F].ToArray().Should().Equal([0, 0, 0xE3]);

        ProDosVolume volume = ProDosVolume.Read(image);
        Entry(volume.SetLocked("OLD", locked: true), RootBlock, 2)[0x1E].Should().Be(0x21);
        volume.SetLocked("OLD", locked: false).Should().Equal(image);

        // A second file of a name, or a storage type ProDOS does not have, stops only what needs to know the free blocks.
        byte[] twice = MediaExplorerFixtures.ProDos(280);
        Entry(twice, RootBlock, 2).CopyTo(Entry(twice, RootBlock, 3));
        Entry(twice, RootBlock, 4)[0] = 0x71;
        ProDosVolume odd = ProDosVolume.Read(twice);
        odd.Invoking(there => there.Delete("OLD")).Should().Throw<InvalidDataException>();
        ProDosVolume.Read(odd.Rename("OLD#2", "N")).List().Take(3).Select(file => file.Name).Should().Equal("DIR", "OLD", "N");

        // A file that only lacks the write bit lists as locked, so it stays as it is.
        entry = Entry(image, RootBlock, 2);
        entry[0x1E] = 0xC1;
        volume = ProDosVolume.Read(image);
        volume.List().Single(file => file.Name == "OLD").Locked.Should().BeTrue();
        volume.Invoking(there => there.Delete("OLD")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(there => there.Rename("OLD", "N")).Should().Throw<IOException>().WithMessage("*locked*");
    }

    /// <summary>
    ///  What ProDOS would not take is refused: names, types, a second file of a name, and room there is not.
    /// </summary>
    [TestMethod]
    public void RefusesWhatProDosCannotHold()
    {
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(280));
        volume.Invoking(there => there.Rename("OLD", "DIR/OLD")).Should().Throw<ArgumentException>().WithMessage("*not a ProDOS name*");
        volume.Invoking(there => there.Rename("OLD", "dir")).Should().Throw<IOException>().WithMessage("*already has 'DIR'*");
        volume.Rename("OLD", "old").Should().Equal(volume.SetLocked("OLD", locked: false));
        volume.Invoking(there => there.MakeDirectory("1ST")).Should().Throw<ArgumentException>();
        volume.Invoking(there => there.MakeDirectory("")).Should().Throw<ArgumentException>();
        volume.Invoking(there => there.MakeDirectory("old")).Should().Throw<IOException>().WithMessage("*already has 'OLD'*");
        volume.Invoking(there => there.MakeDirectory("NONE/NEW")).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Write("NEW", [1], new("DIR"))).Should().Throw<ArgumentException>().WithMessage("*directory's type*");
        volume.Invoking(there => there.Write("NEW", [1], new(ExecutionAddress: 1))).Should().Throw<ArgumentException>();
        volume.Invoking(there => there.Write("NEW", new byte[280 * 512])).Should().Throw<IOException>().WithMessage("*no free blocks*");
        volume.Invoking(there => there.Delete("NONE")).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Delete("")).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Delete("DIR")).Should().Throw<IOException>().WithMessage("*not empty*");
    }

    /// <summary>
    ///  Any run of changes, in nested directories too, leaves each file as it was last written, and no block in two files
    ///  or both used and free.
    /// </summary>
    [TestMethod]
    public void RandomChangesKeepTheVolumeWhole()
    {
        Random random = new(17);
        IDirectoryVolume volume = Open(MediaExplorerFixtures.ProDos(1600), "ProDOS blocks");
        int free = Free(volume);
        volume = Open(volume.MakeDirectory("A"), "ProDOS blocks");
        volume = Open(volume.MakeDirectory("A/B"), "ProDOS blocks");
        string[] directories = ["", "A/", "A/B/"];
        Dictionary<string, byte[]> expected = [];
        for (int step = 0; step < 400; step++)
        {
            string name = $"{directories[random.Next(3)]}F{random.Next(25)}";
            int choice = random.Next(4);
            if (choice == 0 && expected.ContainsKey(name))
            {
                volume = Open(volume.Delete(name), "ProDOS blocks");
                expected.Remove(name);
            }
            else if (choice == 1 && expected.TryGetValue(name, out byte[]? moved) && !expected.ContainsKey($"{name}X"))
            {
                volume = Open(volume.Rename(name, $"{name}X"[(name.LastIndexOf('/') + 1)..]), "ProDOS blocks");
                expected.Remove(name);
                expected[$"{name}X"] = moved;
            }
            else
            {
                // Seedlings, saplings and, now and then, trees.
                byte[] contents = new byte[random.Next(random.Next(10) switch { 0 => 200000, < 4 => 512, _ => 9000 })];
                random.NextBytes(contents);
                if ((contents.Length / 512) + 5 >= Free(volume)) { continue; }
                volume = Open(volume.Write(name, contents, overwrite: true), "ProDOS blocks");
                expected[name] = contents;
            }
        }

        volume.List("A/B").Should().HaveCountGreaterThan(13, "a directory grew");
        directories.SelectMany(directory => volume.List(directory.TrimEnd('/')))
            .Where(file => !file.IsDirectory && file.Path is not "OLD")
            .Select(file => file.Path)
            .Should()
            .BeEquivalentTo(expected.Keys);

        foreach ((string name, byte[] contents) in expected) { volume.Read(name).Should().Equal(contents); }
        foreach (string name in expected.Keys) { volume = Open(volume.Delete(name), "ProDOS blocks"); }
        volume = Open(volume.Delete("A/B"), "ProDOS blocks");
        volume = Open(volume.Delete("A"), "ProDOS blocks");
        Free(volume).Should().Be(free);
        volume.Read("OLD").Should().Equal("OLD"u8.ToArray());
    }

    /// <summary>
    ///  The emulated ProDOS and BASIC.SYSTEM start from a changed disk (A2DeskTop's 800K one, in
    ///  <c>%USERPROFILE%\Retrocore\disks\a2desktop</c>), list the new directory, load what is in it, and change it in
    ///  turn; what they leave reads back, with the space agreeing with the blocks that ProDOS counts.
    /// </summary>
    [TestMethod]
    public void ProDosUsesWhatIsWritten()
    {
        string path = Path.Join(ExternalTestData.Root, "disks", "a2desktop", "A2DeskTop-1.5-en_800k.po");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        // Line 55 counts the free blocks. Without it this ProDOS, 2.4, can say DISK FULL in a new directory after deleting
        // a file from an earlier start, also on a disk that only ProDOS has written.
        const ushort Marker = 0x06;
        const byte Value = 0x5A;
        byte[] data = [.. Enumerable.Range(0, 1500).Select(index => (byte)(index ^ 0x35))];
        string text = """
            10 D$ = CHR$(4)
            20 PRINT D$;"PREFIX /A2.DESKTOP/WORK"
            30 PRINT D$;"BLOAD DATA"
            40 PRINT D$;"BSAVE SAVED,A$4000,L$5DC"
            50 PRINT D$;"DELETE UNWANTED"
            55 PRINT D$;"CAT"
            60 PRINT D$;"RENAME OLD,OLDER"
            70 PRINT D$;"CREATE INNER"
            80 PRINT D$;"BSAVE INNER/DEEP,A$4000,L$5DC"
            90 PRINT D$;"DELETE EMPTY"
            100 PRINT D$;"BLOAD SAVED,A$5000"
            110 PRINT D$;"LOCK SAVED"
            114 PRINT D$;"RENAME LONGER.NAME,LAST"
            115 PRINT D$;"DELETE LAST"
            120 HOME
            130 PRINT D$;"CAT"
            140 PRINT D$;"BRUN PROGRAM"

            """;

        BasicProgram startup = BasicProgram.Parse(text, BasicDialect.AppleSoft).Program ?? throw new AssertFailedException("STARTUP does not parse.");
        IDirectoryVolume volume = Open(File.ReadAllBytes(path), "ProDOS blocks");
        byte[] basic = volume.Read("EXTRAS/BASIC.SYSTEM");
        IDirectoryVolume Next(byte[] image) => volume = Open(image, "ProDOS blocks");
        Next(volume.Delete("DESKTOP.SYSTEM"));
        Next(volume.Delete("CLOCK.SYSTEM"));
        Next(volume.Write("BASIC.SYSTEM", basic, new("SYS", 0x2000)));
        Next(volume.Write("STARTUP", startup.ToImage(address: 0x0801), new("BAS", 0x0801)));
        Next(volume.MakeDirectory("WORK"));
        Next(volume.MakeDirectory("WORK/EMPTY"));
        Next(volume.Write("WORK/DATA", data, new("BIN", 0x4000)));
        Next(volume.Write("WORK/OLD", "OLD\r"u8, new("TXT")));
        Next(volume.Write("WORK/UNWANTED", new byte[3000]));
        Next(volume.Write("WORK/LONGER.NAME", (byte[])[.. data, .. data]));
        byte[] image = volume.Write("WORK/PROGRAM", [0xA9, Value, 0x85, (byte)Marker, 0x60], new("BIN", 0x300));

        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        MemoryBlockDevice disk = new(image, isReadOnly: false);
        machine.Bus.InstallProFile(7).Drive.Insert(disk, path, "PO");
        machine.Reset();
        for (int second = 0; second < 60 && machine.Bus.Peek(Marker) != Value; second++)
        {
            machine.Run(BasicMachines.IIeClock);
        }

        string screen = Screen(machine);
        machine.Bus.Peek(Marker).Should().Be(Value, $"STARTUP ran to its end:\n{screen}");
        Enumerable.Range(0, data.Length).Select(index => machine.Bus.Peek((ushort)(0x5000 + index))).Should().Equal(data);

        byte[] left = new byte[image.Length];
        for (uint block = 0; block < disk.BlockCount; block++)
        {
            disk.ReadBlock(block, left.AsSpan((int)block * 512, 512));
        }

        Next(left);
        volume.List("WORK").Select(file => file.Name).Should().BeEquivalentTo("OLDER", "DATA", "PROGRAM", "SAVED", "INNER");
        volume.Read("WORK/SAVED").Should().Equal(data);
        volume.Read("WORK/INNER/DEEP").Should().Equal(data);
        volume.List("WORK").Single(file => file.Name == "SAVED").Locked.Should().BeTrue();

        // CAT shows each file's lock, name, type and blocks, as the volume lists them.
        foreach (MediaFile file in volume.List("WORK"))
        {
            screen.Should().MatchRegex($@"(?m)^{(file.Locked ? @"\*" : " ")}{file.Name} +{file.Type} +{file.Sectors} ");
        }

        // What ProDOS deleted can be recovered, though it exchanges the halves of a deleted file's index block. Its RENAME
        // leaves the end of a longer name after a shorter one, and nothing says any more where that ended.
        IRecoverableVolume recoverable = (IRecoverableVolume)volume;
        DeletedFile last = recoverable.Deleted().Single(file => file.Path == "WORK/LASTER.NAME");
        IDirectoryVolume recovered = Open(recoverable.Recover(last, "LAST"), "ProDOS blocks");
        recovered.Read("WORK/LAST").Should().Equal([.. data, .. data]);
        int index = left[last.Place + 0x11] | (left[last.Place + 0x12] << 8);
        byte[] exchanged = recoverable.ReadSector(index);
        ((ISectorVolume)recovered).ReadSector(index).Should().Equal([.. exchanged[256..], .. exchanged[..256]]);

        // Everything here can still be deleted, so ProDOS and the volume agree on whose each block is.
        Next(volume.SetLocked("WORK/SAVED", locked: false));
        foreach (string name in (string[])["/INNER/DEEP", "/INNER", "/OLDER", "/DATA", "/PROGRAM", "/SAVED", ""])
        {
            Next(volume.Delete($"WORK{name}"));
        }
    }

    // The 40-column screen.
    private static string Screen(Apple2Machine machine) => string.Join(
        '\n',
        Enumerable.Range(0, 24).Select(row => string.Concat(Enumerable.Range(0, 40).Select(column =>
            (char)(machine.Bus.Peek((ushort)(0x400 + ((row & 7) * 0x80) + ((row >> 3) * 0x28) + column)) & 0x7F)))));

    private static Span<byte> Entry(byte[] image, int block, int index) =>
        MediaExplorerFixtures.Block(image, block).Slice(4 + (index * EntrySize), EntrySize);

    private static IDirectoryVolume Open(byte[] image, string format)
    {
        MediaReading reading = MediaRecognizer.Read(image).First(reading => reading.Format == format);
        return reading.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<IDirectoryVolume>().Subject;
    }

    private static int Free(IMediaVolume volume) => volume.Space?.Free ?? throw new AssertFailedException("The volume has no space.");

    private static byte[] Woz(byte[] blocks)
    {
        WozDisk disk = SectorDiskConverter.Convert(blocks, proDosOrder: true);
        disk.IsWriteProtected = false;
        return disk.Export();
    }

    /// <summary>
    ///  Makes a 2MG image.
    /// </summary>
    /// <param name="blocks">Its blocks, in ProDOS's order.</param>
    /// <returns>The image.</returns>
    internal static byte[] TwoImg(byte[] blocks)
    {
        byte[] image = [.. new byte[64], .. blocks];
        "2IMG"u8.CopyTo(image);
        image[8] = 64;
        image[12] = 1;
        image[24] = 64;
        BinaryPrimitives.WriteInt32LittleEndian(image.AsSpan(28), blocks.Length);
        return image;
    }
}
