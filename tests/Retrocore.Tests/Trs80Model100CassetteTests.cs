// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Model 100's cassette port and buzzer: tapes in and out of WAV files, the motor, SOD and SID, and the ROM's
///  own CSAVE and CLOAD.
/// </summary>
[TestClass]
public sealed class Trs80Model100CassetteTests
{
    /// <summary>
    ///  A saved configuration remembers a folder in the disk drive and its lock, and puts it back.
    /// </summary>
    [TestMethod]
    public void ConfigurationRemembersADiskDrivesFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tpdd-config").FullName;
        try
        {
            Trs80Model100Machine machine = new(new(), new(new byte[Trs80Model100Roms.RomSize]));
            Trs80Model100DebugTarget target = new(machine);
            Trs80Model100DiskDrive drive = machine.Bus.Serial.DiskDrive;
            target.InsertDisk(folder);
            drive.Drive.Volume?.IsWriteProtected = true;
            JsonObject saved = MachineConfiguration.Capture(target);
            (saved["media"]?["tpdd"]?.String("path")).Should().Be(folder);

            drive.Eject();
            MachineConfiguration.Restore(target, saved).Should().BeEmpty();
            drive.Folder?.Path.Should().Be(folder);
            (drive.Media?.WriteProtected).Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Fast and unsupported Skip follow the Model 100's actual tape motion.
    /// </summary>
    [TestMethod]
    public void MediaSpeedTracksTheCassette()
    {
        Trs80Model100Machine machine = new(new(), new(new byte[Trs80Model100Roms.RomSize]));
        Trs80Model100CassetteDrive drive = machine.Bus.CassetteDrive;
        MediaSpeedPolicy speed = new(new Trs80Model100DebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        drive.Play(new Trs80Model100Tape(startsHigh: true, [1000, 1000]), "test.wav");
        speed.Accelerated.Should().BeFalse();

        machine.Bus.Out(0xE0, 0x08);
        machine.StepCycle();
        speed.Active(tape: true).Should().BeSameAs(drive);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: true, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: true, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        speed.TrySkip(out _).Should().BeFalse();

        machine.Bus.Out(0xE0, 0);
        machine.StepCycle();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  A media wait fails instead of spinning forever if the machine powers off.
    /// </summary>
    [TestMethod]
    public void MediaWaitFailsWhenTheMachineCannotAdvance()
    {
        Trs80Model100Machine machine = new(new(), new(new byte[Trs80Model100Roms.RomSize]));
        machine.Bus.Out(0xB0, 0x02);
        machine.Bus.Out(0xB2, 0x10);
        machine.StepCycle();
        machine.IsPoweredOff.Should().BeTrue();

        FluentActions.Invoking(() => MediaRun.Until(new Trs80Model100DebugTarget(machine),
            () => false, 1_000, "Model 100 media"))
            .Should().Throw<AssertFailedException>().WithMessage("*machine did not advance*");
    }

    /// <summary>
    ///  A tape written as a WAV file reads back with the same level changes, each within a sample's time.
    /// </summary>
    [TestMethod]
    public void TapesRoundTripThroughWave()
    {
        // 1200 and 2400 Hz half cycles, as the ROM writes them.
        int[] halves = [1024, 1024, 512, 512, 1024, 1024, 600, 512];
        Trs80Model100Tape tape = new(startsHigh: false, halves);
        Trs80Model100Tape read = Trs80Model100Tape.FromWave(tape.ToWave());
        read.StartsHigh.Should().BeFalse();
        read.HalfCycles.Should().HaveCount(halves.Length, "the file ends a sample after the last change");
        int sample = Trs80Model100Timing.ClockHertz / 44100;
        for (int index = 0; index < read.HalfCycles.Count; index++)
        {
            read.HalfCycles[index].Should().BeCloseTo(halves[index], (uint)sample + 1, "half cycle {0}", index);
        }

        ((Action)(() => Trs80Model100Tape.FromWave("not a wave"u8))).Should().Throw<InvalidDataException>();

        // The same samples as WAVE_FORMAT_EXTENSIBLE with the PCM subformat, and a file that starts silent.
        Trs80Model100Tape extensible = Trs80Model100Tape.FromWave(Extensible(tape.ToWave()));
        extensible.HalfCycles.Should().Equal(read.HalfCycles);
        byte[] silent = new Trs80Model100Tape(startsHigh: true, [5000]).ToWave();
        silent.AsSpan(44).Clear();
        Trs80Model100Tape.FromWave(silent).StartsHigh.Should().BeFalse("silence starts low");
    }

    /// <summary>
    ///  A tape plays only while the motor runs, SID reads its level inverted and is high with no tape, and a recording
    ///  takes SOD's changes only while the motor runs, keeping its level SOD's.
    /// </summary>
    [TestMethod]
    public void TheMotorMovesTheTape()
    {
        Trs80Model100Cassette cassette = new();
        cassette.SerialInput.Should().BeTrue("with no tape, the input is low, so SID is high");
        cassette.Play(new Trs80Model100Tape(startsHigh: true, [10, 20]));
        cassette.SerialInput.Should().BeFalse("a high level reads low");
        for (int cycle = 0; cycle < 50; cycle++) { cassette.Tick(motor: false, output: false); }
        cassette.Position.Should().Be(0, "the motor is off");

        for (int cycle = 0; cycle < 10; cycle++) { cassette.Tick(motor: true, output: false); }
        cassette.Position.Should().Be(1);
        cassette.SerialInput.Should().BeTrue();
        for (int cycle = 0; cycle < 20; cycle++) { cassette.Tick(motor: true, output: false); }
        cassette.AtEnd.Should().BeTrue();

        Trs80Model100Tape recording = new();
        cassette.Record(recording);
        cassette.SerialInput.Should().BeTrue("a recording does not play");
        bool level = false;
        Toggle(cassette, motor: true, [30, 5], ref level);
        Toggle(cassette, motor: false, [100], ref level);
        Toggle(cassette, motor: true, [7], ref level);
        // SOD changed while the motor was stopped, so the tape takes that change as it moves again, a half of one
        // cycle, then the next.
        recording.HalfCycles.Should().Equal(30, 5, 1, 6);
        cassette.SerialInput.Should().Be(!level, "while recording, SID reads SOD back inverted");
        recording.StartsHigh.Should().BeFalse();
    }

    /// <summary>
    ///  The buzzer follows port B bit 5 while bit 2 is set, and the 81C55's timer output while bit 2 is clear and bit 5
    ///  set; the timer's square wave reaches the sound's sink.
    /// </summary>
    [TestMethod]
    public void TheBuzzerFollowsItsSource()
    {
        Trs80Model100Machine machine = new(new(), new(new byte[Trs80Model100Roms.RomSize]));
        Trs80Model100Bus bus = machine.Bus;

        // Port B as outputs, then bit 2 with bit 5 high and low.
        bus.Out(0xB0, 0x02);
        bus.Out(0xB2, 0x24);
        bus.Speaker.Should().BeTrue();
        bus.Out(0xB2, 0x04);
        bus.Speaker.Should().BeFalse();

        // The timer at 100 counts in square-wave mode, its output on the buzzer with bit 2 clear and bit 5 set.
        bus.Out(0xB4, 100);
        bus.Out(0xB5, 0x40);
        bus.Out(0xB0, 0xC2);
        bus.Out(0xB2, 0x20);
        PeakAudioSink sink = new();
        bus.Audio.Sink = sink;
        int changes = 0;
        bool last = bus.Speaker;
        for (int cycle = 0; cycle < 20_000; cycle++)
        {
            machine.StepCycle();
            if (bus.Speaker != last) { changes++; last = bus.Speaker; }
        }

        bus.Audio.Flush();
        changes.Should().BeGreaterThan(100, "the timer toggles the buzzer");
        sink.Peak.Should().BeGreaterThan(0.1f);
        machine.Devices.Should().Equal(bus.CassetteDrive, bus.Serial.DiskDrive, bus.Printer, bus.Serial.Device);

        // The motor stops with the power.
        bus.CassetteDrive.Record(new Trs80Model100Tape(), "tape.wav");
        bus.Out(0xE0, 0x08);
        machine.StepCycle();
        bus.CassetteDrive.Transport.Motor.Should().BeTrue();
        bus.Out(0xB2, 0x10);
        machine.StepCycle();
        machine.IsPoweredOff.Should().BeTrue();
        bus.CassetteDrive.Transport.Motor.Should().BeFalse("the power is off");
    }

    /// <summary>
    ///  A program the ROM saves with CSAVE goes on tape in the blocks MAME 0.264 records (a leader of $55, $7F, a
    ///  header of $D3 and the name, then a data block of $8D and the program), and another machine's ROM loads it
    ///  back with CLOAD; inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void CsaveAndCloadRoundTrip()
    {
        Trs80Model100Machine saver = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(saver, "BASIC\r");
        saver.RunSeconds(1);
        Trs80Model100RomTests.Type(saver, "10 PRINT \"TAPE\";6*7\r");
        Trs80Model100Tape tape = new();
        saver.Bus.CassetteDrive.Record(tape, "tape.wav");
        saver.Bus.CassetteDrive.Activity.Should().Be(DeviceActivity.Idle, "the motor is off until CSAVE runs it");
        Trs80Model100RomTests.Type(saver, "CSAVE \"PROG\"\r");
        saver.RunSeconds(15);
        saver.Bus.CassetteMotor.Should().BeFalse("CSAVE stops the motor when it is done");
        saver.Bus.CassetteDrive.Eject().Should().BeSameAs(tape);

        List<byte[]> blocks = Blocks(tape);
        blocks.Should().HaveCount(2);
        blocks[0][0].Should().Be(0xD3);
        System.Text.Encoding.ASCII.GetString(blocks[0], 1, 6).Should().Be("PROG  ");
        blocks[1][0].Should().Be(0x8D);

        Trs80Model100Machine loader = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(loader, "BASIC\r");
        loader.RunSeconds(1);
        loader.Bus.CassetteDrive.Play(Trs80Model100Tape.FromWave(tape.ToWave()), "tape.wav");
        Trs80Model100RomTests.Type(loader, "CLOAD \"PROG\"\r");
        loader.RunSeconds(15);
        Trs80Model100RomTests.Type(loader, "RUN\r");
        loader.RunSeconds(1);
        string screen = string.Join("\n", loader.ScreenText());
        screen.Should().Contain("Found:PROG").And.Contain("TAPE 42");
    }

    /// <summary>
    ///  The files on a CSAVE's recording read back as RAM holds them, and a tape made of them is the same file again;
    ///  inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void RecordedFilesReadBack()
    {
        Trs80Model100Machine saver = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(saver, "BASIC\r");
        saver.RunSeconds(1);
        Trs80Model100RomTests.Type(saver, "10 PRINT \"TAPE\";6*7\r");
        Trs80Model100Tape tape = new();
        saver.Bus.CassetteDrive.Record(tape, "tape.wav");
        Trs80Model100RomTests.Type(saver, "CSAVE \"PROG\"\r");
        saver.RunSeconds(15);
        saver.Bus.CassetteDrive.Eject();

        Trs80Model100TapeFile file = Trs80Model100TapeFiles.FromTape(tape).Should().ContainSingle().Subject;
        file.Name.Should().Be("PROG");
        file.Extension.Should().Be("BA");
        file.Bytes.Should().Equal([0x12, 0x80, 0x0A, 0x00, 0xA3, 0x20, .. "\"TAPE\";6"u8, 0xD2, (byte)'7', 0x00, 0x00, 0x00]);
        Trs80Model100TapeFiles.FromTape(Trs80Model100Tape.FromWave(tape.ToWave())).Should().ContainSingle()
            .Which.Bytes.Should().Equal(file.Bytes, "a WAV of the recording reads the same");

        // The tape made of the file has the recording's blocks.
        List<byte[]> made = Blocks(Trs80Model100TapeFiles.ToTape([file]));
        List<byte[]> recorded = Blocks(tape);
        made.Should().HaveSameCount(recorded);
        for (int index = 0; index < made.Count; index++)
        {
            made[index].Should().Equal(recorded[index]);
        }
    }

    /// <summary>
    ///  A recording of CSAVE "MY PRG", a name with a space the ROM allows and a file's tape does not, saves as its .BA
    ///  file, the recording a loss; inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void RecordedSpacedNameSaves()
    {
        Trs80Model100Machine saver = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(saver, "BASIC\r");
        saver.RunSeconds(1);
        Trs80Model100RomTests.Type(saver, "10 PRINT 1\r");
        Trs80Model100Tape tape = new();
        saver.Bus.CassetteDrive.Record(tape, "tape.wav");
        Trs80Model100RomTests.Type(saver, "CSAVE \"MY PRG\"\r");
        saver.RunSeconds(15);
        saver.Bus.CassetteDrive.Eject();

        Trs80Model100TapeFiles.FromTape(tape).Should().ContainSingle().Which.Name.Should().Be("MY PRG");
        EncodedImage encoded = new Trs80Model100FileTapeCodec("BA").Encode(tape.Snapshot());
        encoded.Losses.Should().ContainSingle().Which.Should().Contain("MY PRG.BA");
        encoded.Bytes.Should().EndWith([0x00, 0x00, 0x00]);
    }

    /// <summary>
    ///  Save As keeps a tape that is its file's alone whole, as a text of whole blocks the ROM saved without a block of
    ///  $1A is; a file whose name has a space, which CSAVE allows and a file's tape does not, saves with the tape a loss.
    /// </summary>
    [TestMethod]
    public void FileTapeCodecKeepsWhatItCan()
    {
        byte[] text = [.. Encoding.ASCII.GetBytes(new string('t', 256)), 0x1A];
        Trs80Model100Tape saved = Trs80Model100TapeFiles.ToTape([new("TXT", "DO", text)], endWholeText: false);
        EncodedImage whole = new Trs80Model100FileTapeCodec("do").Encode(saved.Snapshot());
        whole.IsLossless.Should().BeTrue();
        whole.Bytes.Should().Equal(text);

        // MYPRG with its P a space and the header's checksum made good again.
        byte[] program = [0x05, 0x80, 0x0A, 0x00, 0x00, 0x00, 0x00];
        List<int> halves = [.. Trs80Model100TapeFiles.ToTape([new("MYPRG", "BA", program)]).HalfCycles];
        byte[] header = [0xD3, .. "MY RG "u8, 0x00, 0x00, 0x05, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00];
        header[^1] = (byte)-header[1..^1].Sum(value => value);
        for (int index = 0; index < header.Length; index++)
        {
            SetByte(halves, (513 * 16) + (index * 18), header[index]);
        }

        Trs80Model100Tape spaced = new(startsHigh: false, halves);
        Trs80Model100TapeFiles.FromTape(spaced).Should().ContainSingle().Which.Name.Should().Be("MY RG");
        EncodedImage encoded = new Trs80Model100FileTapeCodec("BA").Encode(spaced.Snapshot());
        encoded.Losses.Should().ContainSingle().Which.Should().Contain("MY RG.BA");
        encoded.Bytes.Should().Equal(program);
    }

    // Writes a data byte's half cycles at an index: its start bit, its first half stretched, then its eight bits.
    private static void SetByte(List<int> halves, int at, byte value)
    {
        halves[at] = 1392;
        halves[at + 1] = 1028;
        for (int bit = 0; bit < 8; bit++)
        {
            int half = (value & (0x80 >> bit)) != 0 ? 514 : 1028;
            halves[at + 2 + (bit * 2)] = halves[at + 3 + (bit * 2)] = half;
        }
    }

    /// <summary>
    ///  A tape made of a .BA file loads with CLOAD and runs; inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void BasicFileTapeLoads()
    {
        byte[] program = [0x12, 0x80, 0x0A, 0x00, 0xA3, 0x20, .. "\"TAPE\";6"u8, 0xD2, (byte)'7', 0x00, 0x00, 0x00];
        string screen = Load(Trs80Model100TapeFiles.ToTape([new("PROG", "BA", program)]), "CLOAD \"PROG\"\r", "RUN\r");
        screen.Should().Contain("Found:PROG").And.Contain("TAPE 42");
    }

    /// <summary>
    ///  A tape made of a .CO file loads with CLOADM at its address, below the top of memory CLEAR sets; inconclusive
    ///  without the user's ROM.
    /// </summary>
    [TestMethod]
    public void MachineFileTapeLoads()
    {
        byte[] code = [0x00, 0xE0, 0x03, 0x00, 0x00, 0xE0, 0xC9, 0x2A, 0x99];
        string screen = Load(Trs80Model100TapeFiles.ToTape([new("MC", "CO", code)]), "CLEAR 256,57000:CLOADM \"MC\"\r", "?PEEK(57344);PEEK(57345);PEEK(57346)\r");
        screen.Should().Contain(" 201  42  153");
    }

    /// <summary>
    ///  A tape made of a .DO file reads through OPEN "CAS:", across its 256-byte blocks (three of 700 bytes), to the
    ///  end of the text, also when the text fills its last block; inconclusive without the user's ROM.
    /// </summary>
    /// <param name="length">The text's length.</param>
    [TestMethod]
    [DataRow(12)]
    [DataRow(300)]
    [DataRow(512)]
    [DataRow(700)]
    public void TextFileTapeReads(int length)
    {
        string text = string.Concat(Enumerable.Repeat("ABCDEFGHI\r\n", length / 11 + 1))[..(length - 2)] + "Z\n";
        byte[] bytes = [.. Encoding.ASCII.GetBytes(text), 0x1A];
        const string Read = "10 OPEN \"CAS:TXT\" FOR INPUT AS 1\r20 IF EOF(1) THEN 40\r30 A$=INPUT$(1,1):N=N+1:GOTO 20\r";
        const string Count = "40 PRINT \"N=\";N:CLOSE\r";
        string screen = Load(Trs80Model100TapeFiles.ToTape([new("TXT", "DO", bytes)]), Read + Count, then: "RUN\r");
        screen.Should().Contain($"N= {length}", screen);
    }

    /// <summary>
    ///  A tape of a .DO file reads back as the file; a .BA file without its zero link, a .CO file whose header does not
    ///  give its length, and another kind are refused.
    /// </summary>
    [TestMethod]
    public void FileTapesRoundTrip()
    {
        byte[] text = [.. Encoding.ASCII.GetBytes(new string('x', 256)), 0x1A];
        Trs80Model100TapeFile[] files =
        [
            new("ONE", "DO", text),
            new("TWO", "BA", [0x05, 0x80, 0x0A, 0x00, 0x00, 0x00, 0x00]),
            new("THREE", "CO", [0x00, 0xE0, 0x01, 0x00, 0x00, 0xE0, 0xC9])
        ];

        IReadOnlyList<Trs80Model100TapeFile> back = Trs80Model100TapeFiles.FromTape(Trs80Model100TapeFiles.ToTape(files));
        back.Select(file => (file.Name, file.Extension)).Should().Equal([("ONE", "DO"), ("TWO", "BA"), ("THREE", "CO")]);
        for (int index = 0; index < files.Length; index++)
        {
            back[index].Bytes.Should().Equal(files[index].Bytes);
        }

        Action noLink = () => Trs80Model100TapeFiles.ToTape([new("BAD", "BA", [0x05, 0x80])]);
        noLink.Should().Throw<ArgumentException>();
        Trs80Model100Tape paddedCode = Trs80Model100TapeFiles.ToTape([new("PAD", "CO", [.. files[2].Bytes, 0x1A, 0x1A])]);
        Trs80Model100TapeFiles.FromTape(paddedCode).Should().ContainSingle().Subject.Bytes.Should().Equal(files[2].Bytes);
        Action badLength = () => Trs80Model100TapeFiles.ToTape([new("BAD", "CO", [0x00, 0xE0, 0x05, 0x00, 0x00, 0xE0, 0xC9])]);
        badLength.Should().Throw<ArgumentException>();
        Action kind = () => Trs80Model100TapeFiles.ToTape([new("BAD", "TXT", [1])]);
        kind.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A .BA file's tape has the blocks a recording of the ROM's CSAVE "PROG" holds, here as literal bytes: the
    ///  header's kind, name, the length in its third and fourth bytes, a checksum leaving out the kind and 20 zeros;
    ///  the data block's mark, the lines without the zero link, and a checksum leaving out the mark. Its half cycles
    ///  are those CSAVE writes: the motor's wait, the leader's bytes, and each byte's start bit with its first half
    ///  stretched.
    /// </summary>
    [TestMethod]
    public void FileTapesHaveCsavesBlocks()
    {
        byte[] lines = [0x12, 0x80, 0x0A, 0x00, 0xA3, 0x20, .. "\"TAPE\";6"u8, 0xD2, (byte)'7', 0x00];
        Trs80Model100Tape tape = Trs80Model100TapeFiles.ToTape([new("prog", "ba", [.. lines, 0x00, 0x00])]);
        List<byte[]> blocks = Blocks(tape);
        blocks.Should().HaveCount(2);
        blocks[0].Take(38).Should().Equal([0xD3, .. "PROG  "u8, 0x00, 0x00, 0x11, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x77, .. new byte[20]]);
        // Blocks takes each start bit as the ninth bit of the byte before, so the last byte, with none after it, is
        // not read.
        blocks[1].Take(38).Should().Equal([0x8D, .. lines, 0xB9, .. new byte[19]]);

        IReadOnlyList<int> halves = tape.HalfCycles;
        halves[0].Should().Be(1_573_958, "the motor's wait comes first");
        halves.Skip(1).Take(15).Should().Equal([1028, 514, 514, 1028, 1028, 514, 514, 1028, 1028, 514, 514, 1028, 1028, 514, 514]);
        halves[16].Should().Be(1329, "a leader byte's first half is stretched");
        int kind = 513 * 16;
        halves.Skip(kind).Take(4).Should().Equal([1392, 1028, 514, 514], "the kind's start bit, stretched, then its 1");
    }

    /// <summary>
    ///  A tape's files are read past a damaged one: a header whose checksum fails, or a data block cut short, leaves
    ///  its file out and the next is read. A .BA file's lines end at its zero link, whatever pads it; a text the ROM
    ///  saved in whole blocks, with no block of $1A after it, ends where no data block of its own follows.
    /// </summary>
    [TestMethod]
    public void FileTapesReadPastDamage()
    {
        Trs80Model100TapeFile first = new("ONE", "BA", [0x05, 0x80, 0x0A, 0x00, 0x00, 0x00, 0x00]);
        Trs80Model100TapeFile second = new("TWO", "CO", [0x00, 0xE0, 0x01, 0x00, 0x00, 0xE0, 0xC9]);
        Trs80Model100Tape tape = Trs80Model100TapeFiles.ToTape([first, second]);
        List<int> halves = [.. tape.HalfCycles];

        // The header's last name byte, its last bit a 0 made a 1: the header's checksum fails.
        int nameEnd = (513 * 16) + (7 * 18) - 2;
        halves[nameEnd] = halves[nameEnd + 1] = 514;
        IReadOnlyList<Trs80Model100TapeFile> read = Trs80Model100TapeFiles.FromTape(new Trs80Model100Tape(startsHigh: false, halves));
        read.Should().ContainSingle().Which.Name.Should().Be("TWO");

        // The header's kind with its start bit a 1: its bytes do not read, and the next file's do.
        halves = [.. tape.HalfCycles];
        halves[513 * 16] = halves[(513 * 16) + 1] = 514;
        read = Trs80Model100TapeFiles.FromTape(new Trs80Model100Tape(startsHigh: false, halves));
        read.Should().ContainSingle().Which.Name.Should().Be("TWO");

        // The first file's data block cut off, then the second file.
        Trs80Model100Tape cut = Trs80Model100TapeFiles.ToTape([first]);
        List<int> joined = [.. cut.HalfCycles.Take(cut.HalfCycles.Count - 400), .. Trs80Model100TapeFiles.ToTape([second]).HalfCycles];
        Trs80Model100Tape joinedTape = new(startsHigh: false, joined);
        Trs80Model100TapeFiles.FromTape(joinedTape).Should().ContainSingle().Subject.Name.Should().Be("TWO");

        // A .BA file padded past its zero link, as XMODEM pads one.
        Trs80Model100TapeFile padded = new("PAD", "BA", [0x05, 0x80, 0x0A, 0x00, 0x00, 0x00, 0x00, 0x1A, 0x1A, 0x00, 0x00]);
        Trs80Model100Tape padTape = Trs80Model100TapeFiles.ToTape([padded]);
        Trs80Model100TapeFiles.FromTape(padTape).Should().ContainSingle().Subject.Bytes.Should().Equal(first.Bytes);
        Action unended = () => Trs80Model100TapeFiles.ToTape([new("BAD", "BA", [0x05, 0x80, 0x0A, 0x00, 0x41])]);
        unended.Should().Throw<ArgumentException>();
        Action named = () => Trs80Model100TapeFiles.ToTape([new("A.B", "BA", first.Bytes)]);
        named.Should().Throw<ArgumentException>();

        // A text of one whole block as the ROM saves it, with no block of $1A, then a program.
        byte[] text = [.. Encoding.ASCII.GetBytes(new string('t', 256)), 0x1A];
        Trs80Model100Tape saved = Trs80Model100TapeFiles.ToTape([new("TXT", "DO", text), first], endWholeText: false);
        IReadOnlyList<Trs80Model100TapeFile> both = Trs80Model100TapeFiles.FromTape(saved);
        both.Select(file => file.Name).Should().Equal(["TXT", "ONE"]);
        both[0].Bytes.Should().Equal(text);

        // Such a text, then a text whose header is lost: the second's blocks, further on than a text's next block, are
        // not the first's.
        byte[] other = [.. Encoding.ASCII.GetBytes(new string('u', 100)), 0x1A];
        Trs80Model100TapeFile[] texts = [new("TXT", "DO", text), new("LOST", "DO", other)];
        List<int> damaged = [.. Trs80Model100TapeFiles.ToTape(texts, endWholeText: false).HalfCycles];
        // The sync's last bit, a 1, made a 0: the header's block is not found.
        int sync = Trs80Model100TapeFiles.ToTape([texts[0]], endWholeText: false).HalfCycles.Count + (513 * 16);
        damaged[sync - 2] = damaged[sync - 1] = 1028;
        Trs80Model100Tape lost = new(startsHigh: false, damaged);
        Trs80Model100TapeFiles.FromTape(lost).Should().ContainSingle().Subject.Bytes.Should().Equal(text);
        // The bound: a text's second block, with noise of any speed before it as a recording's motor wait may hold, is
        // read up to NextBlockCycles from the first block's checksum, and not further.
        byte[] two = [.. Encoding.ASCII.GetBytes(new string('w', 300)), 0x1A];
        IReadOnlyList<int> plain = Trs80Model100TapeFiles.ToTape([new("TWO", "DO", two)]).HalfCycles;
        int wait = plain.Select((half, index) => (half, index)).Where(pair => pair.half > 100_000).ElementAt(2).index;
        long spare = Trs80Model100TapeFiles.NextBlockCycles - Trs80Model100TapeFiles.GapCycles;
        Trs80Model100TapeFiles.FromTape(Noisy(plain, wait, spare)).Should().ContainSingle().Subject.Bytes.Should().Equal(two);
        Trs80Model100TapeFiles.FromTape(Noisy(plain, wait, spare + 120)).Should().ContainSingle()
            .Subject.Bytes.Should().HaveCount(257, "the second block is past the bound, so the text ends with the first");

        // A text's second block that fails its checksum, or is cut short, is damage: the file is left out.
        List<int> flipped = [.. plain];
        int dataStart = wait + (513 * 16) + 18;
        flipped[dataStart + 4] = flipped[dataStart + 5] = flipped[dataStart + 4] < 700 ? 1028 : 514;
        Trs80Model100TapeFiles.FromTape(new Trs80Model100Tape(startsHigh: false, flipped)).Should().BeEmpty();
        Trs80Model100Tape cutShort = new(startsHigh: false, [.. plain.Take(dataStart + 1000)]);
        Trs80Model100TapeFiles.FromTape(cutShort).Should().BeEmpty();

        // A sync that noise makes by chance before the second block is passed over for the block's own.
        bool[] fakeSync = [false, true, false, true, false, true, false, true, false, true, true, true, true, true, true, true];
        List<int> chance = [.. plain.Take(wait)];
        foreach (bool bit in fakeSync)
        {
            chance.AddRange(bit ? [514, 514] : [1028, 1028]);
        }

        chance.AddRange(plain.Skip(wait));
        Trs80Model100TapeFiles.FromTape(new Trs80Model100Tape(startsHigh: false, chance)).Should().ContainSingle()
            .Subject.Bytes.Should().Equal(two);

        Trs80Model100TapeFiles.NameFrom("my game.v2").Should().Be("MYGAME");
        Action nameless = () => Trs80Model100TapeFiles.NameFrom(" . ");
        nameless.Should().Throw<ArgumentException>();
    }

    // A tape with noise of 60-cycle half cycles, faster than any bit, for so many CPU cycles before the half cycle at
    // an index.
    private static Trs80Model100Tape Noisy(IReadOnlyList<int> halves, int at, long cycles) =>
        new(startsHigh: false, [.. halves.Take(at), .. Enumerable.Repeat(60, (int)(cycles / 120) * 2), .. halves.Skip(at)]);

    // Plays a tape to a fresh machine in BASIC, types what loads from it and runs for 20 seconds, then what runs it,
    // for 40, as a text of three blocks takes.
    private static string Load(Trs80Model100Tape tape, string load, string then)
    {
        Trs80Model100Machine loader = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(loader, "BASIC\r");
        loader.RunSeconds(1);
        loader.Bus.CassetteDrive.Play(tape, "tape");
        Trs80Model100RomTests.Type(loader, load);
        loader.RunSeconds(20);
        Trs80Model100RomTests.Type(loader, then);
        loader.RunSeconds(40);
        return string.Join("\n", loader.ScreenText());
    }

    /// <summary>
    ///  BASIC's BEEP sounds the buzzer; inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void BeepSounds()
    {
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(machine, "BASIC\r");
        machine.RunSeconds(1);
        PeakAudioSink sink = new();
        machine.Bus.Audio.Sink = sink;
        Trs80Model100RomTests.Type(machine, "BEEP\r");
        machine.RunSeconds(1);
        machine.Bus.Audio.Flush();
        sink.Peak.Should().BeGreaterThan(0.1f);
    }

    // A 16-bit mono WAV file rewritten with a WAVE_FORMAT_EXTENSIBLE fmt chunk of 40 bytes, its subformat PCM.
    private static byte[] Extensible(byte[] wave)
    {
        byte[] data = wave[36..];
        byte[] file = new byte[12 + 8 + 40 + data.Length];
        wave.AsSpan(0, 12).CopyTo(file);
        System.Buffers.Binary.BinaryPrimitives.WriteInt32LittleEndian(file.AsSpan(4), file.Length - 8);
        "fmt "u8.CopyTo(file.AsSpan(12));
        System.Buffers.Binary.BinaryPrimitives.WriteInt32LittleEndian(file.AsSpan(16), 40);
        wave.AsSpan(20, 16).CopyTo(file.AsSpan(20));
        System.Buffers.Binary.BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(20), 0xFFFE);
        System.Buffers.Binary.BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(36), 22);
        System.Buffers.Binary.BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(38), 16);
        Convert.FromHexString("0100000000001000800000AA00389B71").CopyTo(file.AsSpan(44));
        data.CopyTo(file.AsSpan(60));
        return file;
    }

    // Changes SOD after each count of cycles, keeping its level from one call to the next.
    private static void Toggle(Trs80Model100Cassette cassette, bool motor, int[] counts, ref bool level)
    {
        foreach (int count in counts)
        {
            for (int cycle = 1; cycle < count; cycle++) { cassette.Tick(motor, level); }
            level = !level;
            cassette.Tick(motor, level);
        }
    }

    // The tape's blocks. A cycle of 2400 Hz is a 1 and one of 1200 Hz a 0, its halves alike; a half that does not
    // pair with the next is skipped. After a leader of $55 (least significant bit first) and $7F, a block is bytes of
    // eight bits, most significant first, each with a ninth after it, up to the next leader.
    private static List<byte[]> Blocks(Trs80Model100Tape tape)
    {
        int threshold = Trs80Model100Timing.ClockHertz / 1800 / 2;
        IReadOnlyList<int> halves = tape.HalfCycles;
        char[] bits = new char[halves.Count];
        int count = 0;
        int index = 0;
        while (index + 1 < halves.Count)
        {
            bool shortFirst = halves[index] < threshold;
            if (shortFirst != halves[index + 1] < threshold)
            {
                index++;
                continue;
            }

            bits[count++] = shortFirst ? '1' : '0';
            index += 2;
        }

        string stream = new(bits, 0, count);
        const string Sync = "1010101011111110";
        List<byte[]> blocks = [];
        int at = stream.IndexOf(Sync, StringComparison.Ordinal);
        while (at >= 0)
        {
            int start = at + Sync.Length;
            int next = stream.IndexOf(Sync, start, StringComparison.Ordinal);
            int end = next < 0 ? stream.Length : next;
            List<byte> bytes = [];
            for (int bit = start; bit + 9 <= end; bit += 9) { bytes.Add(Convert.ToByte(stream.Substring(bit, 8), 2)); }
            blocks.Add([.. bytes]);
            at = next;
        }

        return blocks;
    }
}
