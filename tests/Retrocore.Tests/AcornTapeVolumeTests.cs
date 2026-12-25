// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a BBC Micro's or an Electron's tape, in a UEF image, read and changed.
/// </summary>
[TestClass]
public class AcornTapeVolumeTests
{
    private const string Kind = "tape-bbc";

    // 10 PRINT "BUILT"
    private static readonly byte[] s_program = [0x0D, 0x00, 0x0A, 0x0E, 0x20, 0xF1, 0x20, .. "\"BUILT\""u8, 0x0D, 0xFF];

    private static readonly byte[] s_long = [.. Enumerable.Range(0, 700).Select(value => (byte)(value * 7))];

    /// <summary>
    ///  Files that the cassette filing system's format holds are listed in order, at either rate, in a plain or a
    ///  compressed image.
    /// </summary>
    /// <param name="baud">The rate.</param>
    /// <param name="isCompressed">Whether the image is.</param>
    [TestMethod]
    [DataRow(1200, false)]
    [DataRow(300, true)]
    public void ATapesFiles(int baud, bool isCompressed)
    {
        byte[] image = AcornTapeBuilder.BuildUef(
            [new("PROG", 0xFFFF0E00, 0xFFFF8023, s_program), new("Data", 0x1900, 0x1902, s_long, Locked: true), new("EMPTY", 0, 0, [])],
            baud);

        ITapeVolume volume = Open(isCompressed ? UefFormat.Compress(image) : image);
        volume.FileSystem.Should().Be("Acorn tape");
        volume.Problems.Should().BeEmpty();
        (string, long?, long?, bool, string?)[] files =
            [.. volume.List().Select(file => (file.Path, file.Address, file.ExecutionAddress, file.Locked, file.Problem))];

        files.Should().Equal(
            ("PROG", 0xFFFF0E00, 0xFFFF8023, false, null),
            ("Data", 0x1900, 0x1902, true, null),
            ("EMPTY", 0, 0, false, null));

        volume.Read("PROG").Should().Equal(s_program);
        volume.Read("Data").Should().Equal(s_long);
        volume.Read("EMPTY").Should().BeEmpty();
        volume.Export("Data").Inf.Should().Be("Data 00001900 00001902 000002BC L\n");

        // Two seconds and a half of carrier, the blocks and the pause after them.
        double seconds = volume.Parts[1].Start.TotalSeconds;
        seconds.Should().BeInRange(3, 10);
        volume.Parts[^1].Start.TotalSeconds.Should().BeGreaterThan(seconds + (700 * 10.0 / baud));

        // A change keeps the rate and the compression.
        byte[] changed = volume.Write("NEW", s_long);
        UefFormat.IsCompressed(changed).Should().Be(isCompressed);
        Open(changed).Read("NEW").Should().Equal(s_long);
        Open(changed).Read("Data").Should().Equal(s_long);
        double added = Open(changed).Parts[^1].Length.TotalSeconds;
        added.Should().BeApproximately(volume.Parts[1].Length.TotalSeconds, 0.5);
    }

    /// <summary>
    ///  Files are added, replaced, moved, renamed, locked and deleted, and the others stay as they were.
    /// </summary>
    [TestMethod]
    public void ATapeChanges()
    {
        ITapeVolume volume = Open(Blank(".uef"));
        volume.List().Should().BeEmpty();
        volume.Problems.Should().BeEmpty();
        volume = Open(volume.Write("PROG", s_program, new(Address: 0xFFFF0E00, ExecutionAddress: 0xFFFF8023)));
        volume = Open(volume.Write("Data", s_long, new(Address: 0xFF1900, Locked: true)));
        volume = Open(volume.Write("LAST", s_long));
        Names(volume).Should().Equal("PROG", "Data", "LAST");
        MediaFile data = volume.List()[1];
        (data.Address, data.ExecutionAddress, data.Locked).Should().Be((0xFFFF1900, 0xFFFF1900, true));

        volume.Invoking(tape => tape.Delete("Data")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(tape => tape.Rename("Data", "X")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(tape => tape.Write("Data", s_program, overwrite: true)).Should().Throw<IOException>().WithMessage("*locked*");

        volume = Open(volume.SetLocked("Data", locked: false));
        volume.List()[1].Should().Be(data with { Locked = false });
        volume = Open(volume.Rename("Data", "Other"));
        volume = Open(volume.Write("PROG", s_long, overwrite: true));
        (volume.List()[0].Address, volume.List()[0].ExecutionAddress).Should().Be((0xFFFF0E00, 0xFFFF8023));
        volume = Open(volume.Move("LAST", 0));
        Names(volume).Should().Equal("LAST", "PROG", "Other");
        volume = Open(volume.Delete("PROG"));
        Names(volume).Should().Equal("LAST", "Other");
        volume.Read("Other").Should().Equal(s_long);
        volume.Problems.Should().BeEmpty();
        volume = Open(volume.Delete("LAST"));
        Open(volume.Delete("Other")).List().Should().BeEmpty();
    }

    /// <summary>
    ///  A name, a type or an address that a tape does not have is refused, and a disk's name becomes one it has.
    /// </summary>
    [TestMethod]
    public void WhatATapeDoesNotTakeIsRefused()
    {
        ITapeVolume volume = Open(Blank(".uef"));
        volume.Invoking(tape => tape.Write("ELEVENCHARS", s_program)).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("A/B", s_program)).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("A", s_program, new("PRG"))).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("A", s_program, new(Address: 0x1_0000_0000))).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write(" A", s_program)).Should().Throw<ArgumentException>();
        Open(volume.Write("A B", s_program)).Export("A B").Inf.Should().StartWith("\"A B\" ");
        volume.FitName("$.Menu").Should().Be("Menu");
        volume.FitName("B.Menu").Should().Be("B.Menu");
        volume.FitName("a long file name").Length.Should().BeLessThanOrEqualTo(10);
    }

    /// <summary>
    ///  A rate that a chunk sets holds for the files after it, wherever a change puts them.
    /// </summary>
    [TestMethod]
    public void ATapeOfTwoRatesChanges()
    {
        AcornTones tones = new();
        AcornTapeBuilder.File(tones, "FAST"u8.ToArray(), 0, 0, s_long, locked: false);
        tones.Baud = 300;
        AcornTapeBuilder.File(tones, "SLOW"u8.ToArray(), 0, 0, s_long, locked: false);
        AcornTapeBuilder.File(tones, "SLOWER"u8.ToArray(), 0, 0, s_program, locked: false);
        ITapeVolume volume = Open(UefFormat.Write(tones.HalfCycles));
        Names(volume).Should().Equal("FAST", "SLOW", "SLOWER");
        TimeSpan slow = volume.Parts[1].Length;
        volume = Open(volume.Move("SLOWER", 0));
        volume = Open(volume.Move("SLOW", 2));
        volume = Open(volume.Rename("SLOWER", "FIRST"));
        volume = Open(volume.Rename("FAST", "QUICK"));
        Names(volume).Should().Equal("FIRST", "QUICK", "SLOW");
        volume.List().Should().NotContain(file => file.Problem is string);
        volume.Read("QUICK").Should().Equal(s_long);
        volume.Read("SLOW").Should().Equal(s_long);
        volume.Parts[2].Length.TotalSeconds.Should().BeApproximately(slow.TotalSeconds, 0.01);
    }

    /// <summary>
    ///  A file with damage keeps what reads, says what does not, and is moved as it is.
    /// </summary>
    [TestMethod]
    public void DamageIsSaid()
    {
        byte[] image = AcornTapeBuilder.BuildUef([new("BAD", 0, 0, s_long, Locked: true), new("GOOD", 0, 0, s_program)]);
        List<int> halfCycles = [.. UefFormat.Read(image).HalfCycles];
        List<AcornTapeBlock> blocks = AcornTapeReader.Blocks(halfCycles, []);
        blocks.Should().HaveCount(4);

        // The header of its second block, and a byte of its third.
        List<int> lost = [.. halfCycles];
        lost.RemoveRange(blocks[1].Start + 40, 3);
        ITapeVolume volume = Open(UefFormat.Write(lost));
        volume.List()[0].Problem.Should().Be("Block 01 of it did not read, and is zeros here.");
        volume.Invoking(tape => tape.SetLocked("BAD", locked: false)).Should().Throw<IOException>();
        volume.Read("BAD").Should().Equal([.. s_long[..256], .. new byte[256], .. s_long[512..]]);
        volume.Read("GOOD").Should().Equal(s_program);

        List<int> cut = [.. halfCycles[..(blocks[2].End - 400)], .. halfCycles[blocks[2].End..]];
        volume = Open(UefFormat.Write(cut));
        volume.List()[0].Problem.Should().Be("Block 02 of it did not read whole.");
        volume.Read("BAD").Should().HaveCount(700).And.StartWith(s_long[..640]);
        volume.Invoking(tape => tape.Rename("BAD", "X")).Should().Throw<IOException>().WithMessage("*did not read whole*");
        Names(Open(volume.Delete("BAD"))).Should().Equal("GOOD");
        volume = Open(volume.Move("BAD", 1));
        volume.List()[1].Problem.Should().Be("Block 02 of it did not read whole.");

        volume = Open(UefFormat.Write(halfCycles[..blocks[1].End]));
        volume.List()[0].Problem.Should().Contain("its end is missing");
    }

    /// <summary>
    ///  Two files in one chunk of the image, with no silence between them, are still told apart.
    /// </summary>
    [TestMethod]
    public void FilesInOneChunkChange()
    {
        List<int> halfCycles = [.. AcornTapeBuilder.Build([new("ONE", 0, 0, s_long), new("TWO", 0, 0, s_program)]).HalfCycles];
        halfCycles.RemoveAll(units => units >= AcornTones.Silence);

        // Cycles one by one, as an image of a recording has them, in one chunk of &0114.
        int[] cycles = [.. halfCycles.Where((_, index) => index % 2 == 0)];
        int count = cycles.Length;
        byte[] bits = new byte[(count + 7) / 8];
        for (int index = 0; index < count; index++)
        {
            if (cycles[index] == 2) { bits[index / 8] |= (byte)(1 << (index % 8)); }
        }

        int length = bits.Length + 5;
        byte[] image =
        [
            .. UefFormat.Write([]),
            0x14, 0x01, (byte)length, (byte)(length >> 8), (byte)(length >> 16), 0,
            (byte)count, (byte)(count >> 8), (byte)(count >> 16), (byte)'W', (byte)'W',
            .. bits
        ];

        ITapeVolume volume = Open(image);
        Names(volume).Should().Equal("ONE", "TWO");
        Names(Open([.. image[..12], 0x17, 0x01, 2, 0, 0, 0, 0xB0, 0x04, .. image[12..]])).Should().Equal("ONE", "TWO");
        Open(volume.Rename("ONE", "NEW")).Read("NEW").Should().Equal(s_long);
        volume = Open(volume.Move("TWO", 0));
        Names(volume).Should().Equal("TWO", "ONE");
        volume.Read("ONE").Should().Equal(s_long);
        volume.Read("TWO").Should().Equal(s_program);
    }

    /// <summary>
    ///  What a program's own loader reads stays with the file before it, and a changed name leaves it, the leader and the
    ///  image's description as they are, though they share a chunk with the file.
    /// </summary>
    /// <param name="hasSilence">Whether a silence comes before the loader's data.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ALoadersDataStays(bool hasSilence)
    {
        AcornTones tones = new();
        tones.Carrier(1500);
        AcornTapeBuilder.Blocks(tones, "ONE"u8.ToArray(), 0, 0, s_program, locked: true);
        if (hasSilence) { tones.Gap(AcornTape.UnitsPerSecond); }
        tones.Carrier(600);
        foreach (byte value in s_long) { tones.Byte(value); }
        int own = tones.HalfCycles.Count;
        AcornTapeBuilder.File(tones, "TWO"u8.ToArray(), 0, 0, s_program, locked: false);
        byte[] about = [0x00, 0x00, 4, 0, 0, 0, .. "Mine"u8];
        byte[] written = UefFormat.Write(tones.HalfCycles);
        byte[] image = [.. written[..UefFormat.HeaderLength], .. about, .. written[UefFormat.HeaderLength..]];
        ITapeVolume volume = Open(image);
        volume.Problems.Should().ContainSingle().Which.Should().StartWith("700 bytes beside 'ONE'");
        volume = Open(volume.SetLocked("ONE", locked: false));
        byte[] renamed = volume.Rename("ONE", "$.SAME");
        renamed.AsSpan(UefFormat.HeaderLength).StartsWith(about).Should().BeTrue();
        volume = Open(renamed);
        Names(volume).Should().Equal("SAME", "TWO");
        List<int> left = [.. UefFormat.Read(volume.Delete("TWO")).HalfCycles];
        left[^10_000..].Should().Equal(tones.HalfCycles[(own - 10_000)..own]);
        left[..3000].Should().Equal(tones.HalfCycles[..3000]);
        byte[] moved = volume.Move("TWO", 0);
        moved.AsSpan(UefFormat.HeaderLength).StartsWith(about).Should().BeTrue();
        Open(moved).Problems.Should().ContainSingle().Which.Should().StartWith("700 bytes beside 'SAME'");
        Open(volume.Delete("SAME")).Problems.Should().BeEmpty();
    }

    /// <summary>
    ///  A BBC Micro loads a tape made and changed here.
    /// </summary>
    [TestMethod]
    public void ABbcLoadsAChangedTape()
    {
        ITapeVolume volume = Open(Open(Blank(".uef")).Write("Data", s_long, new(Address: 0x1900)));
        volume = Open(volume.Write("PROG", s_program, new(Address: 0xFFFF0E00, ExecutionAddress: 0xFFFF8023)));
        byte[] image = volume.Rename("PROG", "BUILT");
        BbcMachine machine = BbcMachineTests.Machine();
        BbcMachineTests.RunToPrompt(machine);
        machine.Cassette.Insert(UefFormat.Read(image), "changed.uef");
        machine.Cassette.Play();
        BbcMachineTests.Type(machine, "CHAIN \"BUILT\"\r");
        machine.RunFor(TimeSpan.FromSeconds(30));
        string[] screen = machine.ReadTextScreen();
        screen.Should().Contain(line => line.StartsWith("Data       02 02BC", StringComparison.Ordinal), string.Join('\n', screen));
        screen.Should().Contain(line => line.TrimEnd() == "BUILT", string.Join('\n', screen));
    }

    /// <summary>
    ///  Files copied from a disk to a tape and back keep their names, addresses and locks.
    /// </summary>
    [TestMethod]
    public void FilesGoBetweenADiskAndATape()
    {
        AcornDfsDisk files = AcornDfsDisk.Create();
        files.Add(new('$', "PROG", 0xFFFF0E00, 0xFFFF8023, s_program));
        files.Add(new('B', "Data", 0x1900, 0x1902, s_long, Locked: true));
        ITapeVolume tape = Open(Blank(".uef"));
        IMediaVolume disk = MediaRecognizer.Read(files.ToImage(), ".ssd")[0].Volumes[0];
        VolumeEditor editor = new(new ImageEdit("work.uef", Blank(".uef")), 1);
        VolumeImport import = new(editor, _ => NameTaken.Refuse);
        import.Files(disk, disk.List(), "");
        import.Problems.Should().BeEmpty();
        tape = (ITapeVolume)editor.Volume;
        Names(tape).Should().Equal("B.Data", "PROG");
        (tape.List()[0].Address, tape.List()[0].ExecutionAddress, tape.List()[0].Locked).Should().Be((0x1900, 0x1902, true));

        editor = new(new ImageEdit("work.ssd", NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "acorn"), ".ssd")), 1);
        import = new(editor, _ => NameTaken.Refuse);
        import.Files(tape, tape.List(), "");
        import.Problems.Should().BeEmpty();
        editor.Volume.List().Should().BeEquivalentTo(disk.List());
    }

    /// <summary>
    ///  The command line makes a tape, and an Acorn disk's file goes to it and back with its addresses.
    /// </summary>
    [TestMethod]
    public void TheCommandMakesAndFillsATape()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tape-").FullName;
        try
        {
            string tape = Path.Join(folder, "work.uef");
            string program = Path.Join(folder, "PROG");
            Run(0, "new", tape, Kind).Should().Contain("BBC Micro and Electron tape");
            File.WriteAllBytes(program, s_program);
            File.WriteAllText(program + ".inf", "$.PROG FFFF0E00 FFFF8023 00000010 L\n");
            Run(0, "put", tape, program);
            Run(0, "ls", tape).Should().Contain("Acorn tape").And.Contain("PROG").And.NotContain("$.PROG");
            Run(0, "view", tape, "PROG").Should().Contain("PRINT").And.Contain("BUILT");
            Run(1, "format", tape, "dos33").Should().Contain("is a tape's");
            MediaFile file = Open(File.ReadAllBytes(tape)).List().Should().ContainSingle().Subject;
            (file.Address, file.ExecutionAddress, file.Locked).Should().Be((0xFFFF0E00, 0xFFFF8023, true));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static string Run(int code, params string[] args)
    {
        using StringWriter output = new() { NewLine = "\n" };
        MediaCommand.Run(args, output, output).Should().Be(code, output.ToString());
        return output.ToString();
    }

    private static byte[] Blank(string extension) =>
        NewImage.Create(NewImage.Tapes.Single(each => each.Id == Kind), extension);

    private static ITapeVolume Open(byte[] image) =>
        MediaRecognizer.Read(image).Should().ContainSingle().Subject.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<ITapeVolume>().Subject;

    private static IEnumerable<string> Names(ITapeVolume volume) => volume.List().Select(file => file.Path);
}
