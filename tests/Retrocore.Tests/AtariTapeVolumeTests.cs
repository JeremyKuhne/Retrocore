// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using Retrocore.Media.Atari;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on an Atari 8-bit computer's tape, in a <c>.cas</c> image or a recording of its sound, read and changed.
/// </summary>
[TestClass]
public class AtariTapeVolumeTests
{
    private const string Kind = "tape-atari";

    // 10 PRINT "MADE" and the line that is typed after it, tokenized: the seven pointers, the names and values, which are
    // empty, and the lines.
    private static readonly byte[] s_basic =
    [
        0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x01, 0x01, 0x01, 0x01, 0x0D, 0x01, 0x14, 0x01,
        0x00,
        0x0A, 0x00, 0x0C, 0x0C, 0x20, 0x0F, 0x04, .. "MADE"u8, 0x16,
        0x00, 0x80, 0x07, 0x07, 0x0C, 0x00, 0x16
    ];

    private static readonly byte[] s_text = [.. "HELLO"u8, 0x9B, .. "TAPE"u8, 0x9B];

    private static readonly byte[] s_data = [.. Enumerable.Range(0, 400).Select(value => (byte)(value * 7))];

    /// <summary>
    ///  A tape's files are listed in order by what they are, from a <c>.cas</c> and from its sound.
    /// </summary>
    /// <param name="format">The image's format.</param>
    [TestMethod]
    [DataRow("CAS")]
    [DataRow("WAV")]
    public void ATapesFiles(string format)
    {
        AtariTape tape = new([.. AtariTapeBuilder.File(s_basic), .. AtariTapeBuilder.File(s_text, 3000), .. AtariTapeBuilder.File(s_data, 3000)], "Mine");
        ITapeVolume volume = Open(new AtariTapeCodec(format).Encode(tape.Snapshot()).Bytes);
        volume.FileSystem.Should().Be("Atari tape");
        volume.Problems.Should().BeEmpty();
        Names(volume).Should().Equal("PROGRAM", "TEXT", "DATA");
        volume.List().Should().NotContain(file => file.Problem is string);
        volume.Read("PROGRAM").Should().Equal(s_basic);
        volume.Read("TEXT").Should().Equal(s_text);
        volume.Read("DATA").Should().Equal(s_data);
        volume.Export("PROGRAM").Name.Should().Be("PROGRAM.BAS");
        volume.Parts[1].Start.TotalSeconds.Should().BeApproximately(tape.Blocks.Take(2).Sum(block => block.Duration), 0.1);
    }

    /// <summary>
    ///  Files are added, replaced, moved and deleted, and the tape's description and the others stay.
    /// </summary>
    /// <param name="isWave">Whether the image is a recording.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ATapeChanges(bool isWave)
    {
        AtariTape first = new(AtariTapeBuilder.File(s_basic, baud: 700), "Mine");
        ITapeVolume volume = Open(isWave ? AtariTapeWave.Write(first) : first.ToCas());
        volume = Open(volume.Write("WHATEVER", s_text));
        volume = Open(volume.Write("OTHER", s_data));
        Names(volume).Should().Equal("PROGRAM", "TEXT", "DATA");
        volume = Open(volume.Move("DATA", 0));
        volume = Open(volume.Write("PROGRAM", s_data, overwrite: true));
        volume.List().Should().HaveCount(3);
        volume.Read(volume.List()[1].Path).Should().Equal(s_data);
        volume = Open(volume.Delete("TEXT"));
        byte[] left = volume.Delete(volume.List()[0].Path);
        Open(left).List().Should().ContainSingle().Which.Name.Should().Be("DATA");
        if (isWave)
        {
            Open(left).Invoking(tape => tape.Delete("DATA")).Should().Throw<IOException>().WithMessage("*which machine*");
        }
        else
        {
            AtariTape tape = AtariTape.Load(left);
            tape.Description.Should().Be("Mine");
            tape.Blocks.Should().OnlyContain(block => block.Baud == 700);
            tape.Blocks[1].Gap.Should().Be(3000, "a program that is not BASIC's stops the tape after a record");
            byte[] basic = Open(left).Write("DATA", s_basic, overwrite: true);
            AtariTape.Load(basic).Blocks[1].Gap.Should().Be(250);
            Open(Open(left).Delete("DATA")).List().Should().BeEmpty();
        }

        volume.Invoking(tape => tape.Rename("DATA", "X")).Should().Throw<IOException>().WithMessage("*no name*");
        volume.Invoking(tape => tape.Write("X", s_data, new(Address: 1))).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("X", s_data, new(Locked: true))).Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  A rate holds for the records after it, wherever a change puts them.
    /// </summary>
    [TestMethod]
    public void ATapeOfTwoRatesChanges()
    {
        AtariTape tape = new([.. AtariTapeBuilder.File(s_text), .. AtariTapeBuilder.File(s_data, baud: 820), .. AtariTapeBuilder.File(s_basic, baud: 820)]);
        ITapeVolume volume = Open(tape.ToCas());
        AtariTape moved = AtariTape.Load(volume.Move("PROGRAM", 0));
        moved.Blocks.Select(block => block.Baud).Should().Equal(820, 820, 600, 600, 820, 820, 820, 820, 820);
        Names(Open(moved.ToCas())).Should().Equal("PROGRAM", "TEXT", "DATA");
    }

    /// <summary>
    ///  Damage is said, and what another program recorded stays with the file before it.
    /// </summary>
    [TestMethod]
    public void DamageAndOtherRecordingsAreSaid()
    {
        List<AtariTapeBlock> blocks = [.. AtariTapeBuilder.File(s_data)];
        blocks[1].Data[10] ^= 1;
        AtariTapeBlock other = new(3000, 600, new byte[1000], Durations: null);
        ITapeVolume volume = Open(new AtariTape([.. blocks, other, .. AtariTapeBuilder.File(s_text)]).ToCas());
        volume.Problems.Should().ContainSingle().Which.Should().Contain("beside 'DATA'");
        volume.List()[0].Problem.Should().Be("Record 2 of it did not read whole.");
        Open(Convert(new AtariTape([.. AtariTapeBuilder.File(s_data), other]).ToCas(), "cas", "wav"))
            .Invoking(tape => tape.Write("X", s_text))
            .Should()
            .Throw<IOException>()
            .WithMessage("*.cas image*");

        volume = Open(volume.Move("TEXT", 0));
        volume.Problems.Should().ContainSingle().Which.Should().Contain("beside 'DATA'");

        volume = Open(new AtariTape([.. AtariTapeBuilder.File(s_data).SkipLast(1), .. AtariTapeBuilder.File(s_text)]).ToCas());
        Names(volume).Should().Equal("DATA", "TEXT");
        volume.List()[0].Problem.Should().Contain("ends it did not read");

        // What is before the first file is not left to another.
        volume = Open(new AtariTape([other, .. AtariTapeBuilder.File(s_data), .. AtariTapeBuilder.File(s_text)]).ToCas());
        volume.Invoking(tape => tape.Move("TEXT", 0)).Should().Throw<IOException>();

        volume = Open(new AtariTape([other]).ToCas());
        volume.List().Should().BeEmpty();
        volume.Problems.Should().ContainSingle();
    }

    /// <summary>
    ///  A tape converts between its two formats.
    /// </summary>
    [TestMethod]
    public void TapesConvert()
    {
        byte[] image = Open(Blank(".cas")).Write("A", s_basic);
        byte[] wave = Convert(image, "cas", "wav");
        Open(wave).Read("PROGRAM").Should().Equal(s_basic);
        Open(Convert(wave, "wav", "cas")).Read("PROGRAM").Should().Equal(s_basic);
    }

    /// <summary>
    ///  Files copied from a disk to a tape, which keeps no names, and back.
    /// </summary>
    [TestMethod]
    public void FilesGoBetweenADiskAndATape()
    {
        NewImageKind kind = NewImage.Kinds.First(each => each.Id == "atari");
        VolumeEditor disk = new(new ImageEdit("work.atr", NewImage.Create(kind, ".atr")), 1);
        disk.Change(volume => volume.Write("GAME.BAS", s_basic));
        disk.Change(volume => volume.Write("MENU.BAS", s_basic));
        disk.Change(volume => volume.Write("READ.ME", s_text));
        VolumeEditor tape = new(new ImageEdit("work.cas", Blank(".cas")), 1);
        VolumeImport import = new(tape, _ => NameTaken.Refuse);
        import.Files(disk.Volume, disk.Volume.List(), "");
        import.Problems.Should().BeEmpty();
        tape.Volume.List().Should().HaveCount(3);
        tape.Volume.Read(tape.Volume.List()[1].Path).Should().Equal(s_basic);

        VolumeEditor back = new(new ImageEdit("back.atr", NewImage.Create(kind, ".atr")), 1);
        import = new(back, _ => NameTaken.KeepBoth);
        import.Files(tape.Volume, tape.Volume.List(), "");
        import.Problems.Should().BeEmpty();
        back.Volume.List().Select(file => file.Name).Should().Contain("PROGRAM.BAS").And.Contain("TEXT.TXT").And.HaveCount(3);
    }

    /// <summary>
    ///  An Atari loads a program from a tape made here, and reads the text after it.
    /// </summary>
    /// <param name="isWave">Whether from a recording.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnAtariLoadsATape(bool isWave)
    {
        byte[] image = Open(Open(Blank(".cas")).Write("A", s_basic)).Write("B", s_text);
        if (isWave) { image = Convert(image, "cas", "wav"); }
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        machine.Cassette.Insert(AtariTapeCodec.Load(image).Tape);
        machine.Cassette.Play();
        AtariTapeTests.TapeCommand(machine, "CLOAD");
        AtariMachineTests.Type(machine, "RUN\r");
        machine.ReadTextScreen().Should().Contain(line => line.Trim() == "MADE");
        AtariTapeTests.TapeCommand(machine, "DIM A$(9):OPEN #1,4,0,\"C:\":INPUT #1,A$:PRINT A$:INPUT #1,A$:PRINT A$:CLOSE #1");
        machine.ReadTextScreen().Should().Contain(line => line.Trim() == "HELLO").And.Contain(line => line.Trim() == "TAPE");
    }

    private static byte[] Convert(byte[] image, string from, string to) =>
        ImageConverter.Convert(image, $".{from}", MediaRecognizer.Read(image, $".{from}")[0], to).Image.Bytes;

    private static byte[] Blank(string extension) =>
        NewImage.Create(NewImage.Tapes.Single(each => each.Id == Kind), extension);

    private static ITapeVolume Open(byte[] image) =>
        MediaRecognizer.Read(image).Should().ContainSingle().Subject.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<ITapeVolume>().Subject;

    private static IEnumerable<string> Names(ITapeVolume volume) => volume.List().Select(file => file.Path);
}
