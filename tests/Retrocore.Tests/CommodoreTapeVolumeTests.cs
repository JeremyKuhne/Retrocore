// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a Commodore's tape, in a TAP or T64 image or a recording of its sound, read and changed.
/// </summary>
[TestClass]
public class CommodoreTapeVolumeTests
{
    // 10 PRINT "TAPE";6*7
    private static readonly byte[] s_basic =
        [0x01, 0x08, 0x12, 0x08, 0x0A, 0x00, 0x99, 0x20, 0x22, .. "TAPE"u8, 0x22, 0x3B, 0x36, 0xAC, 0x37, 0x00, 0x00, 0x00];

    private static readonly byte[] s_code = [0x00, 0xC0, 0xA9, 0x01, 0x8D, 0x20, 0xD0, 0x60];

    /// <summary>
    ///  Programs that the kernal's format holds are listed in order, with a disk's contents, from a TAP and from its
    ///  sound.
    /// </summary>
    /// <param name="format">The image's format.</param>
    [TestMethod]
    [DataRow("TAP")]
    [DataRow("WAV")]
    public void ATapesPrograms(string format)
    {
        IReadOnlyList<int> menu = CommodoreTapeBuilder.FromPrg("MENU", s_basic).Pulses;
        IReadOnlyList<int> border = CommodoreTapeBuilder.FromPrg("BORDER", s_code).Pulses;
        CommodoreTape tape = new([.. menu, .. border]);
        ITapeVolume volume = Open(new CommodoreTapeCodec(format).Encode(tape.Snapshot()).Bytes);
        volume.FileSystem.Should().Be("Commodore tape");
        volume.Problems.Should().BeEmpty();
        (string Name, string Type, long? Address, string? Problem)[] files =
            [.. volume.List().Select(file => (file.Name, file.Type, file.Address, file.Problem))];

        files.Should().Equal(("MENU", "PRG", 0x0801, null), ("BORDER", "PRG", 0xC000, null));
        volume.Read("MENU").Should().Equal(s_basic);
        volume.Read("BORDER").Should().Equal(s_code);
        volume.Export("BORDER").Name.Should().Be("BORDER.prg");

        // Each plays for its two headers' and programs' pulses.
        volume.Parts[0].Start.Should().Be(TimeSpan.Zero);
        volume.Parts[1].Start.TotalSeconds.Should().BeApproximately(menu.Sum() / 1e6, 0.1);
    }

    /// <summary>
    ///  Files are added, replaced, moved, renamed and deleted, and the bytes of the others stay.
    /// </summary>
    /// <param name="kind">The kind of tape, or <c>wav</c> for a recording.</param>
    [TestMethod]
    [DataRow("tape-c64")]
    [DataRow("tape-vic20")]
    [DataRow("tape-pet")]
    [DataRow("wav")]
    public void ATapeChanges(string kind)
    {
        byte[] image = kind == "wav" ? Wave(("MENU", s_basic)) : Blank(kind, ".tap");
        ITapeVolume volume = Open(image);
        if (kind != "wav")
        {
            volume.List().Should().BeEmpty();
            volume.Problems.Should().BeEmpty();
            volume = Open(volume.Write("MENU", s_basic));
        }

        byte[] one = [.. volume.Parts.Count == 1 ? volume.Write("MENU", s_basic, overwrite: true) : []];
        volume = Open(one);

        // Two blocks of a data file and a bit.
        byte[] text = [.. Enumerable.Range(0, 400).Select(index => (byte)('A' + (index % 26)))];
        volume = Open(volume.Write("LETTERS", text, Typed("SEQ")));
        volume = Open(volume.Write("BORDER", s_code));
        Names(volume).Should().Equal("MENU", "LETTERS", "BORDER");
        volume.List().Select(file => file.Type).Should().Equal("PRG", "SEQ", "PRG");
        volume.List().Where(file => file.Problem is not null).Should().BeEmpty();
        volume.Read("LETTERS").Should().Equal(text);

        volume = Open(volume.Move("BORDER", 0));
        Names(volume).Should().Equal("BORDER", "MENU", "LETTERS");
        volume = Open(volume.Rename("MENU", "START"));
        volume = Open(volume.Write("BORDER", [0x00, 0xC0, 0x60], overwrite: true));
        Names(volume).Should().Equal("BORDER", "START", "LETTERS");
        volume.Read("BORDER").Should().Equal(0x00, 0xC0, 0x60);
        volume.Read("START").Should().Equal(s_basic);
        volume.Read("LETTERS").Should().Equal(text);
        volume = Open(volume.Delete("BORDER"));
        volume = Open(volume.Delete("LETTERS"));
        Names(volume).Should().Equal("START");

        if (kind == "wav")
        {
            // Nothing in the sound of an empty tape would say whose it is.
            FluentActions.Invoking(() => volume.Delete("START")).Should().Throw<IOException>();
            return;
        }

        volume.Delete("START").Should().Equal(image);
    }

    /// <summary>
    ///  What a tape cannot hold is refused.
    /// </summary>
    [TestMethod]
    public void WhatATapeDoesNotTakeIsRefused()
    {
        ITapeVolume volume = Open(Open(Blank("tape-c64", ".tap")).Write("MENU", s_basic));
        FluentActions.Invoking(() => volume.Write("MENU", s_code)).Should().Throw<IOException>("it is there");
        FluentActions.Invoking(() => volume.Write("SHORT", [1, 8], Typed("PRG"))).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => volume.Write("HIGH", [0xFF, 0xFF, 1, 2], Typed("PRG"))).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => volume.Write("ZERO", [65, 0, 66], Typed("SEQ"))).Should().Throw<ArgumentException>().WithMessage("A zero ends*");
        FluentActions.Invoking(() => volume.Write("USER", [65], Typed("USR"))).Should().Throw<ArgumentException>();
        MediaFileOptions address = new() { Address = 0x1000 };
        FluentActions.Invoking(() => volume.Write("ADDRESS", s_code, address)).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => volume.Write("SEVENTEEN LETTERS", s_code)).Should().Throw<ArgumentException>();

        // The last byte of memory can be a program's.
        Open(volume.Write("TOP", [0xFE, 0xFF, 1, 2], Typed("PRG"))).Read("TOP").Should().Equal(0xFE, 0xFF, 1, 2);
    }

    /// <summary>
    ///  A header that marks the tape's end stays after a file that is added, and one alone leaves the tape empty.
    /// </summary>
    [TestMethod]
    public void AnEndMarkStaysLast()
    {
        List<int> pulses = [.. CommodoreTapeBuilder.FromPrg("MENU", s_basic).Pulses];
        int start = pulses.Count;
        byte[] header = new byte[CommodoreTapeBuilder.HeaderLength];
        header.AsSpan().Fill((byte)' ');
        header[0] = CommodoreTapeReader.EndHeader;
        CommodoreTapeBuilder.Block(pulses, CommodoreTapeBuilder.HeaderLeader, header);
        ITapeVolume volume = Open(TapFormat.Write([.. pulses], TapFormat.C64Machine));
        Names(volume).Should().Equal("MENU");
        byte[] changed = volume.Write("BORDER", s_code);
        Names(Open(changed)).Should().Equal("MENU", "BORDER");
        byte[] mark = TapFormat.Write([.. pulses.Skip(start)], TapFormat.C64Machine)[TapFormat.HeaderLength..];
        changed[^mark.Length..].Should().Equal(mark);
        volume = Open(volume.Delete("MENU"));
        volume.List().Should().BeEmpty();
        volume.Problems.Should().BeEmpty();

        // One between two files is no recording of another program's.
        volume = Open(TapFormat.Write([.. pulses, .. CommodoreTapeBuilder.FromPrg("BORDER", s_code).Pulses]));
        Names(volume).Should().Equal("MENU", "BORDER");
        volume.Problems.Should().BeEmpty();
    }

    /// <summary>
    ///  A byte that does not read from one copy of a block is the other copy's, and one that reads from neither is said.
    /// </summary>
    [TestMethod]
    public void DamageInOneCopyIsRead()
    {
        int[] pulses = [.. CommodoreTapeBuilder.FromPrg("BORDER", s_code).Pulses];
        List<CommodoreTapeBlock> blocks = CommodoreTapeReader.Blocks(pulses);
        blocks.Should().HaveCount(2).And.OnlyContain(block => block.IsWhole);

        // A copy is a countdown, the program and its checksum. The first ends with two pulses more, and each with shorts.
        const int Byte = 20;
        const int Copy = (9 + 6 + 1) * Byte;
        int second = pulses.Length - 80 - Copy;
        int first = second - 79 - 2 - Copy;
        ITapeVolume volume;
        for (int at = 0; at < Byte; at++)
        {
            int[] damaged = [.. pulses];
            Spoil(damaged, first + (11 * Byte) + at);
            Spoil(damaged, second + (13 * Byte) + at);
            volume = Open(TapFormat.Write(damaged));
            volume.List().Should().ContainSingle().Which.Problem.Should().BeNull($"{at}");
            volume.Read("BORDER").Should().Equal(s_code);
        }

        // Two pulses that ran together, in either copy, take only their byte with them, and a silence the copy's rest.
        for (int at = 0; at < Byte; at++)
        {
            foreach (int copy in (int[])[first, second])
            {
                int place = copy + (10 * Byte) + at;
                int[] merged = [.. pulses[..place], pulses[place] + pulses[place + 1], .. pulses[(place + 2)..]];
                int[] silent = [.. pulses[..place], 9000, .. pulses[(place + (3 * Byte))..]];
                foreach (int[] each in (int[][])[merged, silent])
                {
                    volume = Open(TapFormat.Write([.. each, .. pulses]));
                    volume.List().Select(file => file.Problem).Should().Equal([null, null], $"{at}");
                    volume.Read("BORDER").Should().Equal(s_code);
                    volume.Problems.Should().BeEmpty();
                }
            }
        }

        int[] lost = [.. pulses];
        Spoil(lost, first + (11 * Byte) + 4);
        Spoil(lost, second + (11 * Byte) + 4);
        volume = Open(TapFormat.Write(lost));
        volume.List().Should().ContainSingle().Which.Problem.Should().Contain("did not read");

        // It is copied out with a warning, and takes no other file's place in the list.
        Names(Open(volume.Write("AFTER", s_code))).Should().Equal("BORDER", "AFTER");

        // A header that does not read whole is not recorded again as if it did.
        const int Header = (9 + 192 + 1) * Byte;
        int[] unnamed = [.. pulses];
        int start = CommodoreTapeBuilder.HeaderLeader;
        Spoil(unnamed, start + (10 * Byte) + 4);
        Spoil(unnamed, start + Header + 2 + 79 + (10 * Byte) + 4);
        volume = Open(TapFormat.Write(unnamed));
        volume.List().Should().ContainSingle().Which.Problem.Should().Contain("Its header");
        FluentActions.Invoking(() => volume.Rename("BORDER", "OTHER")).Should().Throw<IOException>().WithMessage("*did not read whole*");
        volume = Open(volume.Write("BORDER", s_code, overwrite: true));
        volume.List().Should().ContainSingle().Which.Problem.Should().BeNull();
        volume.Read("BORDER").Should().Equal(s_code);

        static void Spoil(int[] pulses, int at) => pulses.AsSpan(at, 8).Fill(CommodoreTapeBuilder.Short);
    }

    /// <summary>
    ///  A tape whose first copies start badly, or are cut, is read and changed as the machine reads it.
    /// </summary>
    [TestMethod]
    public void ABadStartOrASilenceIsRead()
    {
        // The leader's last pulse ran into the first marker, on a header.
        int[] other = [.. CommodoreTapeBuilder.FromPrg("OTHER", s_basic).Pulses];
        int[] pulses = [.. CommodoreTapeBuilder.FromPrg("BORDER", s_code).Pulses];
        int joint = CommodoreTapeBuilder.HeaderLeader;
        int[] merged = [.. pulses[..(joint - 1)], pulses[joint - 1] + pulses[joint], .. pulses[(joint + 1)..]];

        // And one whose first copy does not read at all.
        int[] unread = [.. pulses];
        unread.AsSpan(joint, (9 + 192) * 20).Fill(CommodoreTapeBuilder.Medium);

        // And one with a tone in its first copy, as a worn place on the tape can sound.
        int[] tone = [.. pulses];
        tone.AsSpan(joint + (29 * 20), 200).Fill(CommodoreTapeBuilder.Short);
        foreach (int[] each in (int[][])[merged, unread, tone])
        {
            byte[] image = TapFormat.Write([.. other, .. each]);
            ITapeVolume volume = Open(image);
            Names(volume).Should().Equal("OTHER", "BORDER");
            volume.List().Where(file => file.Problem is not null).Should().BeEmpty();
            volume.Delete("OTHER")[TapFormat.HeaderLength..].Should().Equal(TapFormat.Write(each)[TapFormat.HeaderLength..]);
            byte[] renamed = Open(volume.Delete("OTHER")).Rename("BORDER", "NEW");
            renamed.Length.Should().BeInRange(TapFormat.HeaderLength + pulses.Length - 2, TapFormat.HeaderLength + pulses.Length);
        }

        // A copy that is cut after bytes that add up to nothing is not the block.
        byte[] zeros = [0x00, 0xC0, .. new byte[40], .. Enumerable.Range(1, 60).Select(index => (byte)index)];
        pulses = [.. CommodoreTapeBuilder.FromPrg("ZEROS", zeros).Pulses];
        const int Copy = (9 + 100 + 1) * 20;
        int second = pulses.Length - 80 - Copy;
        int first = second - 79 - 2 - Copy;
        Range(Cut(pulses, first, 30)).Should().Equal(zeros);

        // One more pulse of noise is no byte.
        int noise = first + (20 * 20);
        int[] noisy = [.. pulses];
        noisy.AsSpan(second + (30 * 20) + 4, 8).Fill(CommodoreTapeBuilder.Short);
        Range([.. noisy[..noise], 100, .. noisy[noise..]]).Should().Equal(zeros);

        // Two that are cut give the longer one's bytes.
        MediaFile cut = Open(TapFormat.Write(Cut(Cut(pulses, second, 60), first, 10))).List().Should().ContainSingle().Subject;
        cut.Problem.Should().Be("It is cut short.");
        cut.Length.Should().Be(2 + 60);

        // A byte of a data file that did not read is not its end.
        ITapeVolume data = Open(Open(Blank("tape-c64", ".tap")).Write("NOTES", "HELLO"u8, Typed("SEQ")));
        byte[] bytes = data.Write("NOTES", "HELLO"u8, Typed("SEQ"), overwrite: true);
        const int Block = (9 + 192 + 1) * 20;
        int end = bytes.Length - 80 - Block;
        bytes.AsSpan(end + (11 * 20) + 4, 8).Fill(0x2B);
        bytes.AsSpan(end - 79 - 2 - Block + (11 * 20) + 4, 8).Fill(0x2B);
        data = Open(bytes);
        data.List()[0].Problem.Should().Contain("did not read");
        data.Read("NOTES").Should().Equal((byte)'H', 0, (byte)'L', (byte)'L', (byte)'O');

        static byte[] Range(int[] pulses) => Open(TapFormat.Write(pulses)).Read("ZEROS");

        // Silence from a byte of a copy's data to its end.
        static int[] Cut(int[] pulses, int copy, int length) =>
            [.. pulses[..(copy + ((9 + length) * 20))], 90_000, .. pulses[(copy + Copy)..]];
    }

    /// <summary>
    ///  Sound that is fast, slow, noisy, upside down or of few samples reads, and takes a new file.
    /// </summary>
    /// <param name="speed">How long its pulses are, in hundredths.</param>
    /// <param name="noise">How loud its noise is, in hundredths of the tape's.</param>
    /// <param name="rate">Its samples a second.</param>
    /// <param name="isInverted">Whether it is upside down.</param>
    [TestMethod]
    [DataRow(100, 0, 44100, false)]
    [DataRow(88, 15, 44100, false)]
    [DataRow(112, 15, 44100, true)]
    [DataRow(100, 5, 22050, true)]
    public void SoundReads(int speed, int noise, int rate, bool isInverted)
    {
        int[] pulses = [.. CommodoreTapeBuilder.FromPrg("MENU", s_basic).Pulses.Select(pulse => pulse * speed / 100)];
        byte[] wave = CommodoreWave.Write(pulses, rate);
        WaveFile file = WaveFile.Read(wave);
        byte[] frames = file.FrameBytes();
        Random random = new(1);
        for (int frame = 0; frame < file.Frames; frame++)
        {
            int sample = file.Sample(frame, 0) / 2;
            sample = (isInverted ? -sample : sample) + random.Next(-163 * noise, (163 * noise) + 1);
            file.PutFrame(frames.AsSpan(frame * file.FrameLength, file.FrameLength), (short)sample);
        }

        ITapeVolume volume = Open(WaveFile.Replace(wave, frames));
        volume.List().Should().ContainSingle().Which.Problem.Should().BeNull();
        volume.Read("MENU").Should().Equal(s_basic);
        volume = Open(volume.Write("BORDER", s_code));
        Names(volume).Should().Equal("MENU", "BORDER");
        volume.Read("BORDER").Should().Equal(s_code);
    }

    /// <summary>
    ///  What a fast loader reads stays with the program before it, and is said.
    /// </summary>
    [TestMethod]
    public void AFastLoadersDataStays()
    {
        Random random = new(2);
        int[] turbo = [.. Enumerable.Range(0, 4000).Select(_ => random.Next(2) == 0 ? 216 : 326)];
        byte[] image = TapFormat.Write([.. CommodoreTapeBuilder.FromPrg("LOADER", s_basic).Pulses, 500_000, .. turbo], TapFormat.C64Machine);
        ITapeVolume volume = Open(image);
        volume.Problems.Should().ContainSingle().Which.Should().Contain("'LOADER'").And.Contain("fast loader");
        ITapeVolume changed = Open(Open(volume.Write("AFTER", s_code)).Move("LOADER", 1));
        Names(changed).Should().Equal("AFTER", "LOADER");
        changed = Open(changed.Delete("AFTER"));
        ((byte[])changed.Write("LOADER", s_basic, overwrite: true)).Length.Should().BeLessThan(image.Length);
        Open(TapFormat.Write(turbo)).Problems.Should().ContainSingle().Which.Should().Contain("no file");
    }

    /// <summary>
    ///  A T64's programs are changed, and its title and its room for more stay.
    /// </summary>
    [TestMethod]
    public void AT64Changes()
    {
        byte[] image = Blank("tape-c64", ".t64");
        T64Format.IsT64(image).Should().BeTrue();
        "MY PROGRAMS"u8.CopyTo(image.AsSpan(0x28));
        ITapeVolume volume = Open(image);
        volume.List().Should().BeEmpty();
        volume = Open(volume.Write("MENU", s_basic));
        volume = Open(volume.Write("BORDER", s_code));
        volume = Open(volume.Move("BORDER", 0));
        volume = Open(volume.Rename("MENU", "START"));
        Names(volume).Should().Equal("BORDER", "START");
        volume.Read("START").Should().Equal(s_basic);
        volume.Read("BORDER").Should().Equal(s_code);
        FluentActions.Invoking(() => volume.Write("TEXT", "Hello"u8, Typed("SEQ"))).Should().Throw<ArgumentException>();
        byte[] changed = volume.Delete("BORDER");
        Encoding.ASCII.GetString(changed.AsSpan(0x28, 11)).Should().Be("MY PROGRAMS");
        T64Format.Read(changed).Pulses.Should().Equal(CommodoreTapeBuilder.FromPrg("START", s_basic).Pulses);
        byte[] empty = Open(changed).Delete("START");
        Open(empty).List().Should().BeEmpty();
        T64Format.Read(empty).Pulses.Should().BeEmpty("it goes in a Datasette as a blank tape");
    }

    /// <summary>
    ///  Tapes convert between their formats, and what is lost is said.
    /// </summary>
    [TestMethod]
    public void TapesConvert()
    {
        ITapeVolume volume = Open(Open(Blank("tape-c64", ".tap")).Write("MENU", s_basic));
        byte[] tap = volume.Write("NOTES", "HELLO"u8, Typed("SEQ"));
        ConvertedImage wave = Convert(tap, "tap", "wav");
        wave.Image.Losses.Should().BeEmpty();
        Names(Open(wave.Image.Bytes)).Should().Equal("MENU", "NOTES");
        ConvertedImage back = Convert(wave.Image.Bytes, "wav", "tap");
        back.Image.Notes.Should().ContainSingle(note => note.Contains("Commodore 64", StringComparison.Ordinal));
        Open(back.Image.Bytes).Read("NOTES").Should().Equal("HELLO"u8.ToArray());

        // A name keeps the characters that are shown as others.
        byte[] slash = Convert(volume.Rename("MENU", "A/B"), "tap", "t64").Image.Bytes;
        T64Format.Programs(slash).Should().ContainSingle().Which.Name.Should().StartWith("A/B "u8.ToArray());

        ConvertedImage programs = Convert(tap, "tap", "t64");
        programs.Image.Losses.Should().HaveCount(2).And.Contain("'NOTES' is a data file.");
        Open(programs.Image.Bytes).Read("MENU").Should().Equal(s_basic);
        Open(Convert(programs.Image.Bytes, "t64", "tap").Image.Bytes).Read("MENU").Should().Equal(s_basic);
        Open(Convert(programs.Image.Bytes, "t64", "wav").Image.Bytes).Read("MENU").Should().Equal(s_basic);
    }

    /// <summary>
    ///  A tape made and changed here loads in a C64, through its kernal.
    /// </summary>
    /// <param name="format">The image's format.</param>
    [TestMethod]
    [DataRow("tap")]
    [DataRow("wav")]
    public void AC64LoadsAChangedTape(string format)
    {
        ITapeVolume volume = Open(Open(Blank("tape-c64", ".tap")).Write("BORDER", s_code));
        volume = Open(volume.Write("MENU", s_basic));
        byte[] image = volume.Write("NOTES", "HELLO\r"u8, Typed("SEQ"));
        if (format == "wav") { image = Convert(image, "tap", "wav").Image.Bytes; }
        image = Open(image).Rename("MENU", "PROG");

        C64Machine machine = C64MachineTests.Machine();
        C64MachineTests.RunToReady(machine);
        (CommodoreTape tape, CommodoreTapeCodec codec) = CommodoreTapeCodec.Load(image);
        machine.Cassette.Insert(tape, "changed", codec.Format);
        machine.Cassette.Play();
        C64MachineTests.Type(machine, "LOAD \"PROG\"\r");
        C64TapeTests.WaitForReady(machine);
        C64MachineTests.Type(machine, "RUN\r");
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND BORDER").And.Contain(line => line.TrimEnd() == "TAPE 42");

        // The data file after it reads to its end.
        C64MachineTests.Type(machine, "NEW\r10 OPEN 1,1,0,\"NOTES\":INPUT#1,A$:PRINT A$;LEN(A$);ST:CLOSE 1\rRUN\r");
        C64TapeTests.WaitForReady(machine);
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "HELLO 5  64");
    }

    /// <summary>
    ///  A PET reads a tape made for it here.
    /// </summary>
    [TestMethod]
    public void APetLoadsATape()
    {
        byte[] program = [0x01, 0x04, 0x12, 0x04, .. s_basic[4..]];
        byte[] image = Open(Blank("tape-pet", ".tap")).Write("PROG", program);
        PetMachine machine = PetMachineTests.Machine(PetModel.Pet2001Basic2);
        PetMachineTests.RunToReady(machine);
        machine.Bus.Cassette1.Insert(TapFormat.Read(image), "made", "TAP");
        machine.Bus.Cassette1.Play();
        PetMachineTests.Type(machine, "LOAD\r");
        MediaRun.Until(new PetDebugTarget(machine), IsReady, 300_000_000, "PET LOAD", tape: MediaSpeed.Normal);
        PetMachineTests.Type(machine, "RUN\r");
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "TAPE 42");

        bool IsReady()
        {
            if (machine.Keyboard.IsTyping) { return false; }
            string? last = machine.ReadTextScreen().LastOrDefault(line => line.Trim().Length != 0);
            return last is not null && last.StartsWith("READY.", StringComparison.Ordinal);
        }
    }

    /// <summary>
    ///  A file goes between a disk and a tape with its name and type, and by the command line.
    /// </summary>
    [TestMethod]
    public void TheCommandMakesAndFillsATape()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tape-").FullName;
        try
        {
            string tape = Path.Join(folder, "work.tap");
            string disk = Path.Join(folder, "work.d64");
            Run(0, "new", tape, "tape-c64").Should().Be($"Made {tape}, a new Commodore 64 tape.\n");
            Run(0, "new").Should().Contain("tape-vic20");
            Run(1, "new", Path.Join(folder, "work.wav"), "tape-c64").Should().Contain("A new Commodore 64 tape is .tap or .t64");
            Run(1, "new", Path.Join(folder, "named.tap"), "tape-c64", "NAME").Should().Contain("Commodore 64 tape");
            Run(0, "ls", tape).Should().Contain("Commodore tape");
            string program = Path.Join(folder, "menu.prg");
            string notes = Path.Join(folder, "notes.seq");
            File.WriteAllBytes(program, s_basic);
            File.WriteAllBytes(notes, "HELLO"u8.ToArray());
            Run(0, "put", tape, program);
            Run(0, "put", tape, notes);
            Run(0, "ls", tape).Should().Contain("MENU").And.Contain("SEQ").And.Contain("NOTES");
            Run(0, "view", tape, "MENU").Should().Contain("10 PRINT \"TAPE\";6*7");
            Run(1, "format", tape, "dos33").Should().Contain("is a tape's");
            Run(0, "map", tape).Should().Contain("Commodore tape").And.Contain("0:00");

            // Apart from menu.prg, which is the same name where case is ignored.
            string got = Directory.CreateDirectory(Path.Join(folder, "got")).FullName;
            Run(0, "get", tape, "MENU", got);
            File.ReadAllBytes(Path.Join(got, "MENU.prg")).Should().Equal(s_basic);

            File.WriteAllBytes(disk, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "commodore"), ".d64", name: null));
            Copy(tape, disk);
            Run(0, "ls", disk).Should().Contain("PRG").And.Contain("MENU").And.Contain("SEQ").And.Contain("NOTES").And.NotContain(".prg");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static void Copy(string from, string to)
        {
            IMediaVolume source = Open(File.ReadAllBytes(from));
            IEditableVolume target = (IEditableVolume)MediaRecognizer.Read(File.ReadAllBytes(to), ".d64")[0].Volumes[0];
            foreach (MediaFile file in source.List())
            {
                byte[] image = target.Write(file.Name, source.Read(file.Path), Typed(file.Type));
                File.WriteAllBytes(to, image);
                target = (IEditableVolume)MediaRecognizer.Read(image, ".d64")[0].Volumes[0];
            }
        }
    }

    private static string Run(int code, params string[] args)
    {
        using StringWriter output = new() { NewLine = "\n" };
        MediaCommand.Run(args, output, output).Should().Be(code, output.ToString());
        return output.ToString();
    }

    private static MediaFileOptions Typed(string? type) => new() { Type = type };

    private static byte[] Blank(string kind, string extension) =>
        NewImage.Create(NewImage.Tapes.Single(each => each.Id == kind), extension);

    private static byte[] Wave(params (string Name, byte[] Contents)[] files) =>
        CommodoreWave.Write([.. files.SelectMany(file => CommodoreTapeBuilder.FromPrg(file.Name, file.Contents).Pulses)]);

    private static ITapeVolume Open(byte[] image) =>
        MediaRecognizer.Read(image).Should().ContainSingle().Subject.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<ITapeVolume>().Subject;

    private static IEnumerable<string> Names(ITapeVolume volume) => volume.List().Select(file => file.Name);

    private static ConvertedImage Convert(byte[] image, string from, string to) =>
        ImageConverter.Convert(image, $".{from}", MediaRecognizer.Read(image, $".{from}")[0], to);
}
