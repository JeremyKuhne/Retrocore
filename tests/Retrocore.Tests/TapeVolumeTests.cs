// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a TRS-80's or Color Computer's tape image, read and changed.
/// </summary>
[TestClass]
public class TapeVolumeTests
{
    private static readonly byte[] s_code = [0x3E, 0x2A, 0x32, 0x3F, 0x3C, 0x18, 0xFE];

    /// <summary>
    ///  A tape's programs are listed in order, and each has the contents that it would have on that machine's disk.
    /// </summary>
    /// <param name="isFast">Whether the tape is at 1500 baud.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AModelIIITapesFiles(bool isFast)
    {
        byte[] basic = Basic(BasicDialect.Level2, "10 PRINT 1\n");
        byte[] tape = [.. Trs80(isFast, [0xD3, 0xD3, 0xD3, (byte)'A', .. basic]), .. Trs80(isFast, SystemTape.Write("CODE", 0x7000, s_code, 0x7001))];
        ITapeVolume volume = Open(tape);

        volume.FileSystem.Should().Be("TRS-80 tape");
        volume.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(("A", "BASIC", null), ("CODE", "SYSTEM", null));
        (volume.List()[1].Address, volume.List()[1].ExecutionAddress).Should().Be((0x7000, 0x7001));
        volume.Read("A").Should().Equal([0xFF, .. basic]);
        (List<(int Address, byte[] Bytes)> blocks, int entry) = LoadModule.Read(volume.Read("CODE"));
        (blocks.Single().Address, entry).Should().Be((0x7000, 0x7001));
        blocks.Single().Bytes.Should().Equal(s_code);
        volume.Export("A").Name.Should().Be("A.BAS");
        volume.Export("CODE").Name.Should().Be("CODE.CMD");

        // The first part starts the tape, and each starts where the one before it ends.
        volume.Parts.Select(part => part.Path).Should().Equal("A", "CODE");
        volume.Parts[0].Start.Should().Be(TimeSpan.Zero);
        volume.Parts[1].Start.Should().Be(volume.Parts[0].Length);
        volume.Parts[0].Length.TotalSeconds.Should().BeApproximately(isFast ? 1.7 : 4.4, 0.2);

        // Recording what is there again changes nothing but the leaders, which are this tape's.
        Open(volume.Write("A", volume.Read("A"), overwrite: true)).Read("A").Should().Equal(volume.Read("A"));
        volume.Write("CODE", volume.Read("CODE"), overwrite: true).AsSpan(tape.Length - 20).SequenceEqual(tape.AsSpan(tape.Length - 20)).Should().BeTrue();
    }

    /// <summary>
    ///  Files are added at the end, moved, renamed and deleted, and the others' bytes stay as they were recorded.
    /// </summary>
    /// <param name="isFast">Whether the tape is at 1500 baud.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AModelIIITapeChanges(bool isFast)
    {
        byte[] first = Trs80(isFast, [0xD3, 0xD3, 0xD3, (byte)'A', .. Basic(BasicDialect.Level2, "10 PRINT 1\n"), 0, 0, 0]);
        byte[] second = Trs80(isFast, SystemTape.Write("CODE", 0x7000, s_code, 0x7000));
        ITapeVolume volume = Open([.. first, .. second]);

        byte[] program = [0xFF, .. Basic(BasicDialect.Level2, "10 GOTO 10\n")];
        byte[] added = volume.Write("LOOP", program);
        added.AsSpan(0, first.Length + second.Length).SequenceEqual((byte[])[.. first, .. second]).Should().BeTrue();
        volume = Open(added);

        // A program's name on a tape is one character.
        Names(volume).Should().Equal("A", "CODE", "L");
        volume.Read("L").Should().Equal(program);

        byte[] moved = volume.Move("CODE", 0);
        moved.Length.Should().Be(added.Length);
        volume = Open(moved);
        Names(volume).Should().Equal("CODE", "A", "L");

        volume = Open(volume.Rename("A", "Z"));
        volume = Open(volume.Rename("CODE", "NEWNAME"[..6]));
        Names(volume).Should().Equal("NEWNAM", "Z", "L");
        volume = Open(volume.Delete("L"));
        Names(volume).Should().Equal("NEWNAM", "Z");
        volume = Open(volume.Delete("NEWNAM"));
        Names(volume).Should().Equal("Z");

        FluentActions.Invoking(() => volume.Delete("Z")).Should().Throw<IOException>();
        FluentActions.Invoking(() => volume.Rename("Z", "TWO")).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => volume.Write("TEXT", "Hello"u8)).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => volume.Write("B", [0xFF, 1, 2, 3])).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => volume.Write("Z", program)).Should().Throw<IOException>("it is there");
        FluentActions.Invoking(() => volume.SetLocked("Z", locked: true)).Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  What a damaged tape has is shown with what is wrong, and its other programs still read.
    /// </summary>
    [TestMethod]
    public void AModelIIITapesDamage()
    {
        byte[] code = SystemTape.Write("CODE", 0x7000, s_code, 0x7000);
        byte[] bad = [.. code];
        bad[^6] ^= 1;
        byte[] basic = [0xD3, 0xD3, 0xD3, (byte)'A', .. Basic(BasicDialect.Level2, "10 PRINT 1\n")];
        ITapeVolume volume = Open([.. Trs80(isFast: false, bad), .. Trs80(isFast: false, [1, 2, 3]), .. Trs80(isFast: false, [4, 5]), .. Trs80(isFast: false, basic[..^3])]);
        Names(volume).Should().Equal("CODE", "DATA", "A");
        volume.List()[0].Problem.Should().Contain("$7000").And.Contain("checksum");
        volume.List()[1].Type.Should().Be("data");
        volume.List()[2].Problem.Should().Contain("ends before");

        // The two lines of data are one file, which has their leaders too.
        volume.Read("DATA").Should().HaveCount((2 * 256) + 5);
        Tapes([.. new byte[300], 0xA5, 1, 2, 3]).Should().BeEmpty("nothing on it is a program");
        Tapes(new byte[1000]).Should().BeEmpty();
        Tapes([]).Should().BeEmpty();
    }

    /// <summary>
    ///  A Level I tape's program and memory, neither of which has a name.
    /// </summary>
    [TestMethod]
    public void ALevel1TapesFiles()
    {
        BasicProgram program = BasicProgram.Parse("10 P. 1\n", BasicDialect.Level1).Program ?? throw new InvalidOperationException();
        ITapeVolume volume = Open(BasicTape.Write(program, 'A'));
        volume.FileSystem.Should().Be("TRS-80 Level I tape");
        MediaFile file = volume.List().Single();
        (file.Type, file.Address).Should().Be(("BASIC", 0x4200));
        BasicProgram.FromImage(BasicDialect.Level1, volume.Read(file.Path)).ToText().Should().Be("10 P. 1\n");

        FluentActions.Invoking(() => volume.Write("CODE", s_code)).Should().Throw<ArgumentException>().WithMessage("*$4200*");
        ITapeVolume changed = Open(volume.Write("CODE", s_code, new(Address: 0x4300)));
        changed.List().Select(item => (item.Type, item.Address)).Should().Equal(("BASIC", 0x4200), ("memory", 0x4300));
        changed.Read(changed.List()[1].Path).Should().Equal(s_code);
        FluentActions.Invoking(() => changed.Rename(changed.List()[0].Path, "A")).Should().Throw<IOException>();
        Open(changed.Move(changed.List()[1].Path, 0)).List().Select(item => item.Type).Should().Equal("memory", "BASIC");
    }

    /// <summary>
    ///  A Color Computer tape's programs, and its text and data, have the contents that Disk BASIC gives them.
    /// </summary>
    [TestMethod]
    public void AColorComputerTapesFiles()
    {
        byte[] program = Basic(BasicDialect.ColorBasicWith(extended: true, disk: 0), "10 PRINT 1\n");
        byte[] first = CocoTape.WriteBasic("PROG", program);
        byte[] second = CocoTape.Write("CODE", 0x3000, s_code, 0x3001);
        ITapeVolume volume = Open([.. first, .. second]);
        volume.FileSystem.Should().Be("Color Computer tape");
        volume.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(("PROG", "BASIC", null), ("CODE", "machine", null));
        volume.Read("PROG").Should().Equal([0xFF, (byte)(program.Length >> 8), (byte)program.Length, .. program]);
        volume.Read("CODE").Should().Equal([0, 0, (byte)s_code.Length, 0x30, 0, .. s_code, 0xFF, 0, 0, 0x30, 1]);

        // The same contents record as the same bytes that the SDK's own tapes have.
        volume.Write("PROG", volume.Read("PROG"), overwrite: true).Should().Equal([.. first, .. second]);
        volume.Write("CODE", volume.Read("CODE"), overwrite: true).Should().Equal([.. first, .. second]);

        byte[] text = "10 PRINT 1\r20 GOTO 10\r"u8.ToArray();
        volume = Open(volume.Write("LIST.BAS"[..4], text, new("BASIC ASCII")));
        volume = Open(volume.Write("NUMBERS", [1, 2, 3, 4, 5, 6]));
        volume.List().Select(file => (file.Name, file.Type)).Should().Equal(
            ("PROG", "BASIC"), ("CODE", "machine"), ("LIST", "BASIC ASCII"), ("NUMBERS", "data"));

        volume.Read("LIST").Should().Equal(text);
        volume.Read("NUMBERS").Should().Equal(1, 2, 3, 4, 5, 6);
        CocoTape.ReadFiles(volume.Move("NUMBERS", 0)).Select(file => file.Name).Should().Equal("NUMBERS", "PROG", "CODE", "LIST");

        volume = Open(volume.Rename("LIST", "other"));
        volume.List()[2].Should().BeEquivalentTo(new { Name = "OTHER", Problem = (string?)null });
        volume = Open(volume.Delete("PROG"));
        Names(volume).Should().Equal("CODE", "OTHER", "NUMBERS");
        FluentActions.Invoking(() => volume.Write("SPLIT", [0, 0, 1, 0x30, 0, 9, 0, 0, 1, 0x40, 0, 9, 0xFF, 0, 0, 0x30, 0])).Should()
            .Throw<ArgumentException>();

        FluentActions.Invoking(() => volume.Write("ALONGERNAME", s_code)).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A Color Computer tape's bad block and missing end are its file's problems, and the next file still reads.
    /// </summary>
    [TestMethod]
    public void AColorComputerTapesDamage()
    {
        byte[] first = CocoTape.Write("ONE", 0x3000, [.. Enumerable.Repeat((byte)0x55, 300)], 0x3000);
        byte[] second = CocoTape.Write("TWO", 0x3000, s_code, 0x3000);
        ITapeVolume whole = Open([.. first, .. second]);
        whole.List().Should().AllSatisfy(file => file.Problem.Should().BeNull());
        Open(whole.Delete("ONE")).Read("TWO").Should().Equal(whole.Read("TWO"));

        byte[] bad = [.. first];
        bad[^20] ^= 1;
        ITapeVolume volume = Open([.. bad, .. second]);
        volume.List()[0].Problem.Should().Contain("checksum");
        volume.Read("TWO").Should().Equal(whole.Read("TWO"));

        // The tape is cut in the first file's end block.
        volume = Open([.. first[..^4], .. second]);
        volume.List().Select(file => (file.Name, file.Problem)).Should().Equal(("ONE", "It has no end block."), ("TWO", null));
        volume.Read("TWO").Should().Equal(whole.Read("TWO"));
    }

    /// <summary>
    ///  Files of the same name have paths of their own, and each is changed alone.
    /// </summary>
    [TestMethod]
    public void TwoFilesOfOneName()
    {
        byte[] one = CocoTape.Write("SAME", 0x3000, [1, 2, 3], 0x3000);
        byte[] two = CocoTape.Write("SAME", 0x3000, [4, 5, 6], 0x3000);
        ITapeVolume volume = Open([.. one, .. two]);
        string[] paths = [.. volume.List().Select(file => file.Path)];
        paths.Should().OnlyHaveUniqueItems();
        volume.Delete(paths[1]).Should().Equal(one);
        volume.Delete(paths[0]).Should().Equal(two);
        volume.Move(paths[1], 0).Should().Equal([.. two, .. one]);
    }

    private static byte[] Basic(BasicDialect dialect, string text) =>
        (BasicProgram.Parse(text, dialect).Program ?? throw new InvalidOperationException("It does not parse.")).ToImage();

    // A recording at 500 or 1500 baud.
    private static byte[] Trs80(bool isFast, byte[] bytes)
    {
        if (bytes is [0, ..]) { bytes = bytes[(bytes.IndexOf((byte)0xA5) + 1)..]; }
        return isFast
            ? [.. Enumerable.Repeat((byte)0x55, 256), 0x7F, .. bytes]
            : [.. new byte[255], 0xA5, .. bytes];
    }

    private static IEnumerable<string> Names(ITapeVolume volume) => volume.List().Select(file => file.Name);

    private static IEnumerable<ITapeVolume> Tapes(byte[] tape) =>
        MediaRecognizer.Read(tape, "cas").SelectMany(reading => reading.Volumes).OfType<ITapeVolume>();

    private static ITapeVolume Open(byte[] tape) => Tapes(tape).Single();
}
