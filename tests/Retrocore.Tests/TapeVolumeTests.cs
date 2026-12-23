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

        bad = SystemTape.Write("CODE", 0x7000, new byte[300], 0x7000);
        bad[bad.AsSpan().LastIndexOf((byte)0x3C)] = 0x3D;
        Open(Trs80(isFast: false, bad)).List()[0].Problem.Should().Contain("no block");

        // The two lines of data are one file, which has their leaders too.
        volume.Read("DATA").Should().HaveCount((2 * 256) + 5);
        Tapes([.. new byte[300], 0xA5, 1, 2, 3]).Should().BeEmpty("nothing on it is a program");
        Tapes(new byte[1000]).Should().BeEmpty();
        Tapes([]).Should().BeEmpty();
    }

    /// <summary>
    ///  A change is refused after which the files could not be told apart, or the image would be no tape, and a file
    ///  cut short does not hide those after it.
    /// </summary>
    [TestMethod]
    public void AChangeThatWouldNotReadIsRefused()
    {
        byte[] basic = Trs80(isFast: false, [0xD3, 0xD3, 0xD3, (byte)'A', .. Basic(BasicDialect.Level2, "10 PRINT 1\n")]);
        byte[] code = Trs80(isFast: false, SystemTape.Write("CODE", 0x7000, s_code, 0x7000));
        byte[] program = [0xFF, .. Basic(BasicDialect.Level2, "10 GOTO 10\n")];

        // The tape ends in a file, which can be deleted or replaced, but not followed.
        ITapeVolume cut = Open([.. basic, .. code[..^2]]);
        cut.List()[1].Problem.Should().Contain("tape ends");
        FluentActions.Invoking(() => cut.Write("LOOP", program)).Should().Throw<IOException>();
        FluentActions.Invoking(() => cut.Move("CODE", 0)).Should().Throw<IOException>();
        cut.Delete("CODE").Should().Equal(basic);

        // One that is cut in the middle of a tape ends where the next starts.
        ITapeVolume middle = Open([.. code[..^3], .. basic]);
        Names(middle).Should().Equal("CODE", "A");
        middle.List()[0].Problem.Should().Contain("next file");
        middle.Delete("CODE").Should().Equal(basic);

        // A short leader is enough only at the start.
        ITapeVolume brief = Open([.. basic[245..], .. code]);
        Names(brief).Should().Equal("A", "CODE");
        FluentActions.Invoking(() => brief.Move("A", 1)).Should().Throw<IOException>();
        brief.Delete("A").Should().Equal(code);

        ITapeVolume data = Open([.. basic, .. Trs80(isFast: false, [1, 2])]);
        FluentActions.Invoking(() => data.Delete("A")).Should().Throw<IOException>().WithMessage("*last program*");
        FluentActions.Invoking(() => data.Write("CODE", LoadModule.Write(0x7000, s_code, 0x7000), new("SYSTEM"))).Should().Throw<ArgumentException>();

        // A program of the other kind goes in one's place, under its name.
        ITapeVolume other = Open(data.Write("A", LoadModule.Write(0x7000, s_code, 0x7000), overwrite: true));
        other.List().Select(file => (file.Name, file.Type)).Should().Equal(("A", "SYSTEM"), ("DATA", "data"));
        other = Open(Open([.. basic, .. code]).Write("CODE", program, overwrite: true));
        other.List().Select(file => (file.Name, file.Type)).Should().Equal(("A", "BASIC"), ("C", "BASIC"));

        // The same name with an extension is the same file, and a replaced one keeps a name that a new one cannot have.
        code["CODE"u8.Length] = 0;
        int name = code.AsSpan().IndexOf("CODE"u8);
        code[name + 1] = (byte)' ';
        ITapeVolume spaced = Open(code);
        spaced.List().Single().Name.Should().Be("C_DE");
        spaced.Write("C_DE.CMD", spaced.Read("C_DE"), overwrite: true).Should().Equal(code);
        FluentActions.Invoking(() => spaced.Write("C_DE.CMD", spaced.Read("C_DE"))).Should().Throw<IOException>();
    }

    /// <summary>
    ///  Damaged tapes list without an exception, and each change of one either is refused or leaves the other files'
    ///  contents as they were.
    /// </summary>
    [TestMethod]
    public void DamagedTapesKeepTheirOtherFiles()
    {
        byte[] basic = Basic(BasicDialect.Level2, "10 PRINT 1\n");
        byte[][] tapes =
        [
            [.. Trs80(isFast: false, [0xD3, 0xD3, 0xD3, (byte)'A', .. basic]), .. Trs80(isFast: false, SystemTape.Write("CODE", 0x7000, s_code, 0x7000)), .. Trs80(isFast: false, [1, 2])],
            [.. Trs80(isFast: true, SystemTape.Write("CODE", 0x5555, s_code, 0x5555)), .. Trs80(isFast: true, [0xD3, 0xD3, 0xD3, (byte)'A', .. basic])],
            [.. CocoTape.Write("ONE", 0x3000, [.. Enumerable.Repeat((byte)0x55, 300)], 0x3000), .. CocoTape.WriteBasic("TWO", basic), .. CocoTape.Write("THREE", 0x3000, s_code, 0x3000)]
        ];

        Random random = new(1);
        for (int round = 0; round < 3000; round++)
        {
            List<byte> bytes = [.. tapes[round % tapes.Length]];
            int at = random.Next(bytes.Count);
            switch (random.Next(3))
            {
                case 0:
                    bytes[at] ^= (byte)(1 << random.Next(8));
                    break;
                case 1:
                    bytes.RemoveRange(at, random.Next(1, Math.Min(300, bytes.Count - at + 1)));
                    break;
                default:
                    bytes.InsertRange(at, new byte[random.Next(1, 40)]);
                    break;
            }

            foreach (ITapeVolume volume in Tapes([.. bytes]))
            {
                string[] paths = [.. volume.List().Select(file => file.Path)];
                int index = random.Next(paths.Length);
                int place = random.Next(paths.Length);
                string[] kept = [.. paths.Where(path => path != paths[index]).Select(path => Contents(volume, path))];
                List<string> moved = [.. kept];
                moved.Insert(place, Contents(volume, paths[index]));
                Changed(() => volume.Delete(paths[index]), kept);
                Changed(() => volume.Move(paths[index], place), [.. moved]);
            }
        }

        static void Changed(Func<byte[]> change, string[] contents)
        {
            byte[] tape;
            try
            {
                tape = change();
            }
            catch (IOException)
            {
                return;
            }

            ITapeVolume volume = Open(tape);
            volume.List().Select(file => Contents(volume, file.Path)).Should().Equal(contents);
        }

        // Data has the leaders after it too, whose lengths can go to another.
        static string Contents(ITapeVolume volume, string path)
        {
            MediaFile file = volume.List().Single(file => file.Path == path);
            return file.Type == "data" && volume.FileSystem == "TRS-80 tape" ? "data" : file.Length is null ? "none" : Convert.ToHexString(volume.Read(path));
        }
    }

    /// <summary>
    ///  A tape with many records of data reads in time that grows with its length.
    /// </summary>
    [TestMethod]
    [Timeout(20_000, CooperativeCancellation = false)]
    public void ManyRecordsOfData()
    {
        byte[] record = [.. new byte[32], 0xA5];
        byte[] tape = [.. Enumerable.Repeat(record, 100_000).SelectMany(bytes => bytes), .. Trs80(isFast: false, SystemTape.Write("CODE", 0x7000, s_code, 0x7000))];
        Names(Open(tape)).Should().Equal("DATA", "CODE");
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
            ("PROG", "BASIC"), ("CODE", "machine"), ("LIST", "BASIC ASCII"), ("NUMBERS", "data ASCII"));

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

        // A bad byte in a name block is its own file's problem.
        byte[] misnamed = [.. second];
        misnamed[misnamed.AsSpan().IndexOf("TWO"u8)] ^= 2;
        volume = Open([.. first, .. misnamed, .. first]);
        volume.List().Select(file => file.Problem is null).Should().Equal(true, false, true);
        volume.List()[1].Problem.Should().Contain("name block");
        volume.Delete("ONE").Should().Equal([.. misnamed, .. first]);

        // A damaged block is not left out without a word, nor a file whose name block is not one.
        byte[] blocks = [.. first];
        int block = blocks.AsSpan().IndexOf((byte[])[0x55, 0x3C, 1, 45]);
        blocks[block + 1] ^= 1;
        volume = Open([.. blocks, .. second]);
        volume.List().Select(file => file.Problem is null).Should().Equal(false, true);
        blocks = [.. first];
        blocks[blocks.AsSpan().IndexOf((byte[])[0x3C, 0, 15]) + 1] = 9;
        volume = Open([.. blocks, .. second]);
        volume.List().Single().Name.Should().Be("TWO");
        volume.Problems.Should().ContainSingle().Which.Should().Contain("beside 'TWO'");
        volume = Open([.. second, .. blocks, .. second]);
        volume.List().Should().HaveCount(2);
        volume.Problems.Should().ContainSingle();

        // Data can be larger than memory.
        byte[] large = [.. Enumerable.Range(0, 70_000).Select(index => (byte)(index * 7))];
        Open(whole.Write("LARGE", large)).Read("LARGE").Should().Equal(large);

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
