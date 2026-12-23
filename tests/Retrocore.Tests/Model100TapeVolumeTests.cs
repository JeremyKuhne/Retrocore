// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a recording of a Model 100's tape, read and changed.
/// </summary>
[TestClass]
public class Model100TapeVolumeTests
{
    private static readonly byte[] s_text = Encoding.ASCII.GetBytes("Milk\r\nEggs\r\n");
    private static readonly byte[] s_code = [0x00, 0xE0, 3, 0, 0x01, 0xE0, 0x3E, 0x2A, 0xC9];

    /// <summary>
    ///  A recording's files are listed in order, with the contents that a disk drive's have.
    /// </summary>
    [TestMethod]
    public void ARecordingsFiles()
    {
        ITapeVolume volume = Open(Wave());
        volume.FileSystem.Should().Be("Model 100 tape");
        volume.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(
            ("PROG.BA", "BASIC", null),
            ("LIST.DO", "text", null),
            ("CODE.CO", "machine", null));

        volume.Read("prog.ba").Should().Equal(Program("10 PRINT 6*7\n"));
        volume.Read("LIST.DO").Should().Equal(s_text);
        volume.Read("CODE.CO").Should().Equal(s_code);
        (volume.List()[2].Address, volume.List()[2].ExecutionAddress).Should().Be((0xE000, 0xE001));

        // Each header and block has about three seconds of wait and leader before it.
        volume.Parts[0].Start.Should().Be(TimeSpan.Zero);
        volume.Parts[1].Start.TotalSeconds.Should().BeApproximately(volume.Parts[0].Length.TotalSeconds, 0.001);
        volume.Parts.Sum(part => part.Length.TotalSeconds).Should().BeApproximately(new WaveTape(Wave()).Seconds, 0.001);

        FilePreview.Of(volume.FileSystem, volume.List()[0], volume.Read("PROG.BA")).Text.Should().Contain("PRINT 6*7");
        FilePreview.Of(volume.FileSystem, volume.List()[1], volume.Read("LIST.DO")).Text.Should().Contain("Eggs");
        CodeListing.Of(volume.FileSystem, volume.List()[2], volume.Read("CODE.CO")).Text.Should().Contain("E001  2A");
    }

    /// <summary>
    ///  Files are added, replaced, renamed, moved and deleted, and the sound of the others stays as it was recorded.
    /// </summary>
    /// <param name="bits">The bits of a sample, 32 of which are a float.</param>
    /// <param name="channels">The channels.</param>
    [TestMethod]
    [DataRow(8, 1)]
    [DataRow(16, 1)]
    [DataRow(16, 2)]
    [DataRow(24, 2)]
    [DataRow(32, 1)]
    public void ARecordingChanges(int bits, int channels)
    {
        byte[] wave = As(Wave(), bits, channels);
        ITapeVolume volume = Open(wave);
        byte[] added = volume.Write("LOOP.BA", Program("10 GOTO 10\n"));
        volume = Open(added);
        Names(volume).Should().Equal("PROG.BA", "LIST.DO", "CODE.CO", "LOOP.BA");
        volume.Read("LOOP.BA").Should().Equal(Program("10 GOTO 10\n"));
        added.AsSpan(44, wave.Length - 44).SequenceEqual(wave.AsSpan(44)).Should().BeTrue();

        byte[] longer = [.. Enumerable.Repeat((byte)'x', 512)];
        volume = Open(volume.Write("LIST.DO", longer, overwrite: true));
        Names(volume).Should().Equal("PROG.BA", "LIST.DO", "CODE.CO", "LOOP.BA");
        volume.Read("LIST.DO").Should().Equal(longer);

        volume = Open(volume.Rename("CODE.CO", "beep"));
        volume = Open(volume.Rename("PROG.BA", "FIRST.BA"));
        volume = Open(volume.Move("LOOP.BA", 0));
        Names(volume).Should().Equal("LOOP.BA", "FIRST.BA", "LIST.DO", "BEEP.CO");
        volume.Read("BEEP.CO").Should().Equal(s_code);
        volume.Read("FIRST.BA").Should().Equal(Program("10 PRINT 6*7\n"));

        volume = Open(volume.Delete("LIST.DO"));
        volume = Open(volume.Delete("LOOP.BA"));
        Names(volume).Should().Equal("FIRST.BA", "BEEP.CO");
        volume.Read("FIRST.BA").Should().Equal(Program("10 PRINT 6*7\n"));
        volume = Open(volume.Delete("FIRST.BA"));
        ((Action)(() => volume.Delete("BEEP.CO"))).Should().Throw<IOException>();
    }

    /// <summary>
    ///  What the machine does not have on a tape is refused.
    /// </summary>
    [TestMethod]
    public void WhatIsNoFileIsRefused()
    {
        ITapeVolume volume = Open(Wave());
        Refused(() => volume.Write("A.TXT", s_text));
        Refused(() => volume.Write("TOOLONG.DO", s_text));
        Refused(() => volume.Write("A.DO", [1, 0, 2]));
        Refused(() => volume.Write("A.DO", [1, 0x1A, 2]));
        Refused(() => volume.Write("A.BA", s_text));
        Refused(() => volume.Write("A.DO", [.. Enumerable.Repeat((byte)'x', 0x10001)]));
        Refused(() => volume.Write("A.BA", []));
        Refused(() => volume.Write("A.CO", s_code.AsSpan(0, 8)));
        Refused(() => volume.Write("A.CO", [.. s_code, 0]));
        Refused(() => volume.Write("A.CO", s_code, new(Address: 0xE000)));
        Refused(() => volume.Rename("LIST.DO", "LIST.BA"));
        ((Action)(() => volume.SetLocked("LIST.DO", locked: true))).Should().Throw<NotSupportedException>();
        volume.FitName("shopping list.txt").Should().Be("SHOPPI.DO");
        volume.FitName("Maze.bas", 2).Should().Be("MAZE2.BA");
        volume.FitName("a.co").Should().Be("A.CO");

        // Not enough samples a second for the tones.
        ITapeVolume coarse = Open(Tape().ToWave(11025));
        coarse.Read("LIST.DO").Should().Equal(s_text);
        Open(coarse.Write("LIST.DO", s_code.AsSpan(4, 1), overwrite: true)).Read("LIST.DO").Should().Equal(s_code[4]);
        MediaRecognizer.Read(Tape().ToWave(4000), "wav").Single().Volumes.Should().BeEmpty();
    }

    /// <summary>
    ///  A file whose sound is damaged is listed with what is wrong, and the others still read, change and move.
    /// </summary>
    [TestMethod]
    public void ARecordingsDamage()
    {
        byte[] wave = Wave();
        ITapeVolume whole = Open(wave);
        int end = 44 + ((int)(whole.Parts[1].Start.TotalSeconds * 44100) * 2);

        // The zeros after a block take about 150 ms, and 13,000 bytes.
        wave.AsSpan(end - 17000, 1500).Clear();
        ITapeVolume volume = Open(wave);
        volume.List().Select(file => (file.Name, file.Problem is null)).Should().Equal(
            ("PROG.BA", false),
            ("LIST.DO", true),
            ("CODE.CO", true));

        ((Action)(() => volume.Read("PROG.BA"))).Should().Throw<InvalidDataException>();
        volume = Open(volume.Move("PROG.BA", 2));
        volume = Open(volume.Rename("PROG.BA", "LOST"));
        Names(volume).Should().Equal("LIST.DO", "CODE.CO", "LOST.BA");
        volume.Read("CODE.CO").Should().Equal(s_code);
        volume = Open(volume.Write("LOST.BA", Program("10 END\n"), overwrite: true));
        volume.Read("LOST.BA").Should().Equal(Program("10 END\n"));

        // A file cut short plays what it has.
        ITapeVolume cut = Open(Wave()[..^17000]);
        cut.Problems.Should().ContainSingle().Which.Should().Contain("data chunk");
        cut.List()[2].Problem.Should().NotBeNull();
        Open(cut.Delete("CODE.CO")).Problems.Should().BeEmpty();
    }

    /// <summary>
    ///  Sound that is no file's stays: what is before the first, quiet at the end, and a block whose header does not read,
    ///  of which the volume says so.
    /// </summary>
    [TestMethod]
    public void OtherSoundStays()
    {
        byte[] wave = Wave();
        byte[] quiet = WaveFile.Replace(wave, [.. wave[44..], .. new byte[44100 * 4]]);
        ITapeVolume volume = Open(quiet);
        volume = Open(volume.Write("NOTE.DO", s_text));
        volume = Open(volume.Move("PROG.BA", 3));
        Names(volume).Should().Equal("LIST.DO", "CODE.CO", "NOTE.DO", "PROG.BA");
        volume.Problems.Should().BeEmpty();

        // With a hum before the first, and clicks after the last.
        byte[] hum = [.. Enumerable.Range(0, 44100).SelectMany(index => BitConverter.GetBytes((short)(8000 * Math.Sin(index * Math.Tau * 60 / 44100))))];
        byte[] clicks = new byte[44100 * 4];
        for (int click = 1; click <= 3; click++) { clicks.AsSpan(click * 44100, 20).Fill(0x40); }
        volume = Open(WaveFile.Replace(wave, [.. hum, .. wave[44..], .. clicks]));
        volume = Open(volume.Write("NOTE.DO", s_text));
        volume = Open(volume.Move("PROG.BA", 1));
        volume = Open(volume.Move("CODE.CO", 0));
        Names(volume).Should().Equal("CODE.CO", "LIST.DO", "PROG.BA", "NOTE.DO");

        // The first header is lost, and its file's block is before the second.
        wave.AsSpan(44 + (44100 * 6) + 26000, 20000).Clear();
        volume = Open(wave);
        Names(volume).Should().Equal("LIST.DO", "CODE.CO");
        volume.Problems.Should().ContainSingle().Which.Should().Contain("'LIST.DO'");
        byte[] before = wave[44..(44 + (44100 * 13))];
        byte[] renamed = volume.Rename("LIST.DO", "FOOD");
        renamed.AsSpan(44, before.Length).SequenceEqual(before).Should().BeTrue();
        Names(Open(renamed)).Should().Equal("FOOD.DO", "CODE.CO");
        byte[] replaced = volume.Write("LIST.DO", "Tea\r\n"u8, overwrite: true);
        replaced.AsSpan(44, before.Length).SequenceEqual(before).Should().BeTrue();
        Open(replaced).Read("LIST.DO").Should().Equal("Tea\r\n"u8.ToArray());
    }

    /// <summary>
    ///  A quarter of an hour of quiet is on the tape as any other.
    /// </summary>
    [TestMethod]
    public void ALongQuiet()
    {
        byte[] wave = Tape().ToWave(11025);
        ITapeVolume volume = Open(WaveFile.Replace(wave, [.. wave[44..], .. new byte[11025 * 2 * 900], .. wave[44..]]));
        Names(volume).Should().Equal("PROG.BA", "LIST.DO", "CODE.CO", "PROG.BA", "LIST.DO", "CODE.CO");
        volume.Parts[4].Start.TotalSeconds.Should().BeApproximately(900 + (wave.Length / 22050.0) + volume.Parts[0].Length.TotalSeconds, 0.1);
        volume.Read("CODE.CO#2").Should().Equal(s_code);
        volume = Open(volume.Delete("PROG.BA#2"));
        Names(volume).Should().Equal("PROG.BA", "LIST.DO", "CODE.CO", "LIST.DO", "CODE.CO");
    }

    /// <summary>
    ///  A file keeps a name that a new one cannot have when its contents change.
    /// </summary>
    [TestMethod]
    public void AReplacedFileKeepsItsName()
    {
        byte[] wave = [.. Trs80Model100TapeFiles.ToTape(new("", "DO", s_text), "my f/x"u8.ToArray()).ToWave()];
        ITapeVolume volume = Open(wave);
        Names(volume).Should().Equal("my f_x.DO");
        byte[] changed = volume.Write("my f_x.DO", "Tea\r\n"u8, overwrite: true);
        Trs80Model100TapeFiles.FromTape(Trs80Model100Tape.FromWave(changed)).Single().Name.Should().Be("my f/x");
        Open(changed).Read("my f_x.DO").Should().Equal("Tea\r\n"u8.ToArray());
        volume = Open(volume.Write("A/B.DO", s_text));
        volume = Open(volume.Write("A/B.DO", "Tea\r\n"u8, overwrite: true));
        Names(volume).Should().Equal("my f_x.DO", "A_B.DO");
    }

    /// <summary>
    ///  Other chunks of the file, before and after its samples, stay.
    /// </summary>
    [TestMethod]
    public void OtherChunksStay()
    {
        byte[] wave = Wave();
        byte[] note = [.. "LIST"u8, 6, 0, 0, 0, .. "INFOab"u8];
        byte[] both = [.. wave[..36], .. note, .. wave[36..], .. note];
        BinaryPrimitives.WriteInt32LittleEndian(both.AsSpan(4), both.Length - 8);
        byte[] changed = Open(both).Delete("LIST.DO");
        changed.AsSpan(36, note.Length).SequenceEqual(note).Should().BeTrue();
        changed.AsSpan(changed.Length - note.Length).SequenceEqual(note).Should().BeTrue();
        BinaryPrimitives.ReadInt32LittleEndian(changed.AsSpan(4)).Should().Be(changed.Length - 8);
        Names(Open(changed)).Should().Equal("PROG.BA", "CODE.CO");

        // One says how many samples there are.
        byte[] counted = [.. wave[..36], .. "fact"u8, 4, 0, 0, 0, 9, 9, 9, 9, .. wave[36..]];
        changed = Open(counted).Delete("LIST.DO");
        BinaryPrimitives.ReadInt32LittleEndian(changed.AsSpan(44)).Should().Be((changed.Length - 56) / 2);
    }

    /// <summary>
    ///  A listing goes to the tape as the machine's tokens, and text and other BASICs' programs as text.
    /// </summary>
    [TestMethod]
    public void TextAndBasicConvert()
    {
        ConvertedFile program = Converted(TextConversion.FromLocal("Model 100 tape", "hello.bas", "10 PRINT 6*7\n"u8.ToArray()));
        (program.Name, program.Problem).Should().Be(("hello.BA", null));
        program.Contents.Should().Equal(Program("10 PRINT 6*7\n"));
        ConvertedFile text = Converted(TextConversion.FromLocal("Model 100 tape", "list.txt", "Milk\nEggs\n"u8.ToArray()));
        text.Name.Should().Be("list.DO");
        text.Contents.Should().Equal(s_text);
        byte[] coco = Image("10 PRINT 1\n", BasicDialect.ColorBasic);
        ConvertedFile other = Converted(TextConversion.Between(
            "Color Computer tape",
            new("A", "A", "BASIC", coco.Length + 3),
            [0xFF, (byte)(coco.Length >> 8), (byte)coco.Length, .. coco],
            "Model 100 tape",
            "A.BAS"));

        other.Name.Should().Be("A.DO");
        Encoding.ASCII.GetString(other.Contents).Should().Be("10 PRINT 1\r\n");
    }

    /// <summary>
    ///  The machine loads a program that was put on a recording, and one after files that moved and went.
    /// </summary>
    [TestMethod]
    public void TheMachineLoadsAChangedTape()
    {
        ITapeVolume volume = Open(Wave());
        volume = Open(volume.Write("LOOP.BA", Program("10 PRINT 8*9\n")));
        volume = Open(volume.Delete("PROG.BA"));
        volume = Open(volume.Rename("LOOP.BA", "NEW"));
        byte[] wave = volume.Move("NEW.BA", 1);
        Trs80Model100CassetteTests.Load(Trs80Model100Tape.FromWave(wave), "CLOAD \"NEW\"\r", "RUN\r").Should().Contain("72");
    }

    private static void Refused(Action change) => change.Should().Throw<ArgumentException>();

    private static string[] Names(ITapeVolume volume) => [.. volume.List().Select(file => file.Name)];

    private static ITapeVolume Open(byte[] wave) =>
        MediaRecognizer.Read(wave, "wav").Single().Volumes.Single().Should().BeAssignableTo<ITapeVolume>().Subject;

    // A program's lines, without the link that ends them in memory.
    private static byte[] Program(string text) => Image(text, BasicDialect.Model100)[..^2];

    private static byte[] Image(string text, BasicDialect dialect) =>
        BasicProgram.Parse(text, dialect).Program.Should().BeOfType<BasicProgram>().Subject.ToImage();

    private static ConvertedFile Converted(ConvertedFile? file) => file.Should().BeOfType<ConvertedFile>().Subject;

    private static Trs80Model100Tape Tape() => Trs80Model100TapeFiles.ToTape(
    [
        new("PROG", "BA", [.. Program("10 PRINT 6*7\n"), 0, 0]),
        new("LIST", "DO", s_text),
        new("CODE", "CO", s_code)
    ]);

    private static byte[] Wave() => Tape().ToWave();

    // A 16-bit mono file in another format.
    private static byte[] As(byte[] wave, int bits, int channels)
    {
        if ((bits, channels) == (16, 1)) { return wave; }
        int count = (wave.Length - 44) / 2;
        int width = bits / 8;
        byte[] made = new byte[44 + (count * width * channels)];
        wave.AsSpan(0, 44).CopyTo(made);
        BinaryPrimitives.WriteInt32LittleEndian(made.AsSpan(4), made.Length - 8);
        BinaryPrimitives.WriteInt16LittleEndian(made.AsSpan(20), (short)(bits == 32 ? 3 : 1));
        BinaryPrimitives.WriteInt16LittleEndian(made.AsSpan(22), (short)channels);
        BinaryPrimitives.WriteInt32LittleEndian(made.AsSpan(28), 44100 * width * channels);
        BinaryPrimitives.WriteInt16LittleEndian(made.AsSpan(32), (short)(width * channels));
        BinaryPrimitives.WriteInt16LittleEndian(made.AsSpan(34), (short)bits);
        BinaryPrimitives.WriteInt32LittleEndian(made.AsSpan(40), made.Length - 44);
        for (int index = 0; index < count * channels; index++)
        {
            short sample = BinaryPrimitives.ReadInt16LittleEndian(wave.AsSpan(44 + (index / channels * 2)));
            Span<byte> at = made.AsSpan(44 + (index * width), width);
            switch (bits)
            {
                case 8:
                    at[0] = (byte)((sample >> 8) + 128);
                    break;
                case 32:
                    BinaryPrimitives.WriteSingleLittleEndian(at, sample / 32768f);
                    break;
                default:
                    BinaryPrimitives.WriteInt16LittleEndian(at[(width - 2)..], sample);
                    break;
            }
        }

        return made;
    }
}
