// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Atari;

namespace Retrocore.Tests;

/// <summary>
///  The 410 Program Recorder and the OS's <c>C:</c> handler: BASIC's tape commands, a boot tape, and MAME's Serpentine
///  tape (<c>%USERPROFILE%\Retrocore\atari8-media\tapes</c>).
/// </summary>
/// <remarks>
///  <para>
///   MAME 0.289 can't check these: its <c>a800</c> cassette is unfinished (the driver lists it as a TODO), and its
///   decoder, counting 44.1 kHz ticks between zero crossings, takes some half-cycles of the 5,327 Hz mark for space.
///   The tapes here are checked by the OS itself, which tests each record's checksum.
///  </para>
/// </remarks>
[TestClass]
public class AtariTapeTests
{
    private static string Text(string[] screen) => string.Join('\n', screen.Select(line => line.TrimEnd()));

    /// <summary>
    ///  Fast and unsupported Skip follow the 410's motor on both Atari models.
    /// </summary>
    /// <param name="model">The Atari model.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari400)]
    [DataRow(AtariModel.Atari800)]
    public void MediaSpeedTracksThe410(AtariModel model)
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]), model);
        MediaSpeedPolicy speed = new(new AtariDebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        machine.Cassette.Insert(new AtariTape());
        machine.Cassette.Play();
        speed.Accelerated.Should().BeFalse();

        machine.Bus.Write(0xD302, 0x34);
        machine.Cassette.Tick();
        machine.Cassette.Activity.Should().Be(DeviceActivity.Reading);
        speed.Active(tape: true).Should().BeSameAs(machine.Cassette);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: true, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: true, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        speed.TrySkip(out _).Should().BeFalse();

        machine.Cassette.Stop();
        machine.Cassette.Tick();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
        machine.Cassette.Play();
        machine.Cassette.Tick();
        speed.Accelerated.Should().BeTrue();
        machine.Cassette.Eject();
        machine.Cassette.Play();
        machine.Cassette.Tick();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse();

        machine.Cassette.Insert(new AtariTape());
        machine.Cassette.Play();
        machine.Cassette.Tick();
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Write(0xD302, 0x3C);
        machine.Cassette.Tick();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  Every cycle the 410 plays, its level and block are what the block's bits and tones give at that cycle's time,
    ///  through records and raw tone, stops and starts, rewinds, PLAY pressed again and another tape put in.
    /// </summary>
    [TestMethod]
    public void EveryCyclePlaysTheTapesLevel()
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]), AtariModel.Atari800);
        double hertz = AtariTiming.CpuHertz(machine.Bus.Standard);
        Random random = new(410);
        AtariTape[] tapes = [Tape(), Tape()];
        AtariTape tape = tapes[0];
        machine.Cassette.Insert(tape);
        machine.Cassette.Play();
        machine.Bus.Write(0xD302, 0x34);
        long cycles = 0;
        int block = 0;
        int changes = 0;
        bool last = true;
        int wrong = 0;
        for (int step = 0; step < 6_000_000; step++)
        {
            if (step % 700_001 == 700_000)
            {
                switch (random.Next(4))
                {
                    case 0:
                        machine.Bus.Write(0xD302, 0x3C);
                        machine.Cassette.Tick();
                        machine.Cassette.Level.Should().BeTrue("a stopped tape rests at mark");
                        machine.Bus.Write(0xD302, 0x34);
                        break;
                    case 1:
                        machine.Cassette.Rewind();
                        (cycles, block) = (0, 0);
                        break;
                    case 2:
                        machine.Cassette.Play();
                        break;
                    default:
                        tape = ReferenceEquals(tape, tapes[0]) ? tapes[1] : tapes[0];
                        machine.Cassette.Insert(tape);
                        machine.Cassette.Play();
                        (cycles, block) = (0, 0);
                        break;
                }
            }

            machine.Cassette.Tick();
            cycles++;
            while (block < tape.Blocks.Count && cycles / hertz >= tape.Blocks[block].Duration)
            {
                cycles -= (long)(tape.Blocks[block].Duration * hertz);
                block++;
            }

            bool level = block >= tape.Blocks.Count || tape.Blocks[block].LevelAt(cycles / hertz);
            if (level != machine.Cassette.Level || block != machine.Cassette.Block) { wrong++; }
            if (level != last) { changes++; }
            last = level;
        }

        wrong.Should().Be(0);
        changes.Should().BeGreaterThan(1_000, "the tapes should play data");

        AtariTape Tape()
        {
            List<AtariTapeBlock> blocks = [];
            for (int index = 0; index < 60; index++)
            {
                byte[] data = new byte[random.Next(0, 24)];
                random.NextBytes(data);
                ushort[] durations = [.. Enumerable.Range(0, random.Next(0, 80)).Select(_ => (ushort)random.Next(0, 40))];
                blocks.Add(random.Next(3) == 0
                    ? new(random.Next(0, 40), 600, [], durations)
                    : new(random.Next(0, 40), random.Next(300, 9000), data, Durations: null));
            }

            return new(blocks);
        }
    }

    // Runs until the motor has stopped and BASIC is READY, for up to some emulated seconds.
    private static void RunToReady(AtariMachine machine, int seconds = 60)
    {
        AtariDebugTarget target = new(machine);
        bool started = machine.Cassette.Motor;
        MediaRun.Until(target, () =>
        {
            if (machine.Cassette.Motor) { started = true; }
            string[] screen = machine.ReadTextScreen();
            // The screen scrolls only once it is full, so the prompt is the last line with text, not the last row.
            bool ready = screen.LastOrDefault(line => line.Trim().Length != 0)?.Trim() == "READY";
            return started && ready && !machine.Cassette.Motor && !machine.Keyboard.IsTyping;
        }, (ulong)target.ClockHertz * (ulong)seconds, "Atari tape command", tape: MediaSpeed.Normal,
            checkInterval: target.ClockHertz / 4);
    }

    /// <summary>
    ///  An old READY prompt cannot finish a tape wait before the motor has started.
    /// </summary>
    [TestMethod]
    public void StaleReadyDoesNotFinishATapeCommand()
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]));
        machine.Bus.Write(0x58, 0x00);
        machine.Bus.Write(0x59, 0x20);
        for (int i = 0; i < "READY".Length; i++)
        {
            machine.Bus.Write((ushort)(0x2000 + (23 * 40) + i), (byte)("READY"[i] - 0x20));
        }

        machine.ReadTextScreen()[^1].Trim().Should().Be("READY");
        FluentActions.Invoking(() => RunToReady(machine, seconds: 1)).Should().Throw<AssertFailedException>()
            .WithMessage("*Atari tape command*");
    }

    /// <summary>
    ///  Types a tape command and presses RETURN at the OS's beep, as the <c>C:</c> handler asks.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="command">The command.</param>
    internal static void TapeCommand(AtariMachine machine, string command)
    {
        AtariMachineTests.Type(machine, command + "\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        AtariMachineTests.Type(machine, "\r");
        machine.RunFor(TimeSpan.FromSeconds(2));
        RunToReady(machine);
    }

    /// <summary>
    ///  <c>CSAVE</c> records the program on a blank tape (the OS's 20-second leader, then its records), and
    ///  <c>CLOAD</c> reads it back.
    /// </summary>
    [TestMethod]
    public void CsaveAndCloadRoundTrip()
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "10 PRINT \"FROM TAPE\"\r");

        AtariTape tape = new();
        machine.Cassette.Insert(tape);
        machine.Cassette.Record();
        TapeCommand(machine, "CSAVE");
        machine.Cassette.Stop();
        tape.IsDirty.Should().BeTrue();
        tape.Blocks.Count.Should().BeGreaterThanOrEqualTo(2);
        tape.Blocks[0].Gap.Should().BeInRange(15_000, 25_000, "the OS writes a long leader");
        tape.Blocks[0].Baud.Should().BeInRange(590, 610);
        tape.Blocks[^1].Data[2].Should().Be(0xFE, "the last record ends the file");

        machine.Cassette.Rewind();
        machine.Cassette.Play();
        AtariMachineTests.Type(machine, "NEW\r");
        TapeCommand(machine, "CLOAD");
        AtariMachineTests.Type(machine, "RUN\r");
        string[] screen = machine.ReadTextScreen();
        screen.Should().Contain(line => line.Trim() == "FROM TAPE", Text(screen));
    }

    /// <summary>
    ///  A gap longer than a <c>.cas</c> chunk's 16-bit field is saved as the longest it holds, not wrapped, and a
    ///  record longer than its length field goes as two chunks, the second with no gap.
    /// </summary>
    [TestMethod]
    public void LongGapsAndRecordsFitTheFields()
    {
        AtariTape tape = new([new(Gap: 70_000, Baud: AtariTape.StandardBaud, Data: [0x55, 0x55, 0xFC], Durations: null)]);
        AtariTape.Load(tape.ToCas()).Blocks.Should().ContainSingle().Which.Gap.Should().Be(70_000);
        tape = new(
        [
            new(65_535, 600, [], Durations: null),
            new(200_000, 600, [], [40, 40]),
            new(65_536, 820, [1], Durations: null),
            new(600_000, 820, [], Durations: null)
        ]);

        AtariTape.Load(tape.ToCas()).Duration.Should().BeApproximately(tape.Duration, 0.0001);
        AtariTape.Load(tape.ToCas()).Blocks.Should().HaveCount(3);

        AtariTurboSignal pulses = new(AtariTurboKind.States, new(44_100, FallsFirst: true, HighBitFirst: false), [10, 0, 10, 0]);
        tape = new([new(150_000, 600, [], Durations: null, pulses)]);
        AtariTape.Load(tape.ToCas()).Blocks.Should().ContainSingle().Which.Gap.Should().Be(150_000);

        byte[] data = new byte[70_000];
        data.AsSpan().Fill(0x5A);
        tape = new([new(Gap: 100, Baud: AtariTape.StandardBaud, Data: data, Durations: null)]);
        IReadOnlyList<AtariTapeBlock> blocks = AtariTape.Load(tape.ToCas()).Blocks;
        blocks.Should().HaveCount(2);
        blocks[0].Gap.Should().Be(100);
        blocks[1].Gap.Should().Be(0);
        blocks.Sum(block => block.Data.Length).Should().Be(70_000);

        // Raw tone splits after an even number of runs, so the second chunk starts on space as its run does.
        ushort[] durations = new ushort[40_001];
        for (int i = 0; i < durations.Length; i++) { durations[i] = (ushort)(1 + (i % 3)); }
        AtariTapeBlock tone = new(Gap: 0, Baud: AtariTape.StandardBaud, Data: [], Durations: durations);
        blocks = AtariTape.Load(new AtariTape([tone]).ToCas()).Blocks;
        blocks.Should().HaveCount(2);
        double split = blocks[0].Duration;
        foreach (double at in (double[])[split - 0.00005, split + 0.00005, split + 0.5, tone.Duration - 0.00005])
        {
            bool level = at < split ? blocks[0].LevelAt(at) : blocks[1].LevelAt(at - split);
            level.Should().Be(tone.LevelAt(at), $"the level {at} s in");
        }
    }

    /// <summary>
    ///  A tape protected after RECORD goes down records nothing, and <c>CSAVE</c> runs on without the recorder failing.
    /// </summary>
    [TestMethod]
    public void TapeProtectedAfterRecordKeepsItsBlocks()
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "10 PRINT \"FROM TAPE\"\r");

        AtariTape tape = new();
        tape.Append(new(Gap: 1000, Baud: AtariTape.StandardBaud, Data: [0x55, 0x55, 0xFC], Durations: null));
        machine.Cassette.Insert(tape);
        machine.Cassette.Record();
        tape.IsWriteProtected = true;
        TapeCommand(machine, "CSAVE");
        machine.Cassette.Stop();
        tape.Blocks.Should().ContainSingle("the protected tape keeps the block it had");
    }

    /// <summary>
    ///  <c>SAVE "C:"</c> and <c>LOAD "C:"</c> go through CIO to the cassette, the same round trip.
    /// </summary>
    [TestMethod]
    public void SaveAndLoadThroughCio()
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "10 PRINT \"THROUGH CIO\"\r");
        AtariTape tape = new();
        machine.Cassette.Insert(tape);
        machine.Cassette.Record();
        TapeCommand(machine, "SAVE \"C:\"");
        machine.Cassette.Stop();

        // The tape survives a trip through a .cas file.
        AtariTape copy = AtariTape.Load(tape.ToCas());
        copy.Blocks.Should().HaveCount(tape.Blocks.Count);
        machine.Cassette.Insert(copy);
        machine.Cassette.Play();
        AtariMachineTests.Type(machine, "NEW\r");
        TapeCommand(machine, "LOAD \"C:\"");
        AtariMachineTests.Type(machine, "RUN\r");
        string[] screen = machine.ReadTextScreen();
        screen.Should().Contain(line => line.Trim() == "THROUGH CIO", Text(screen));
    }

    /// <summary>
    ///  Holding START at power-on boots the tape: the OS loads its records at the boot header's address, calls the
    ///  code after the header, and jumps through <c>DOSVEC</c>, which the code set.
    /// </summary>
    [TestMethod]
    public void StartBootsATape()
    {
        byte[] program =
        [
            0x00, 0x01, 0x00, 0x30, 0x14, 0x30,             // one record at $3000, CASINI = $3014 (an RTS)
            0xA9, 0x55, 0x8D, 0x00, 0x06,                   // $3006: LDA #$55; STA $0600
            0xA9, 0x15, 0x85, 0x0A, 0xA9, 0x30, 0x85, 0x0B, // DOSVEC = $3015
            0x18, 0x60,                                     // $3013: CLC; RTS
            0x4C, 0x15, 0x30                                // $3015: JMP $3015
        ];

        AtariMachine machine = AtariMachineTests.Machine();
        machine.Cassette.Insert(AtariTapeBuilder.BootTape(program));
        machine.Cassette.Play();
        machine.Keyboard.ConsoleKeys = AtariConsoleKeys.Start;
        machine.RunFor(TimeSpan.FromSeconds(2));
        machine.Keyboard.ConsoleKeys = AtariConsoleKeys.None;
        AtariMachineTests.Type(machine, "\r");
        AtariDebugTarget target = new(machine);
        MediaRun.Until(target, () => machine.Bus.Peek(0x0600) == 0x55
            && machine.Processor.Registers.ProgramCounter is >= 0x3015 and <= 0x3017,
            (ulong)target.ClockHertz * 30, "tape boot's DOSVEC", tape: MediaSpeed.Normal);

        machine.Bus.Peek(0x0600).Should().Be(0x55, "the boot code ran");
        machine.Processor.Registers.ProgramCounter.Should().BeInRange((ushort)0x3015, (ushort)0x3017, "DOSVEC runs");
    }

    /// <summary>
    ///  Serpentine, a commercial boot tape from MAME's <c>a800_cass</c> list, loads its game (82 of its 140 blocks; the
    ///  rest are another side's levels) through the OS's boot and its own loader, which times each record's
    ///  <c>$55</c> bytes for the baud rate as the OS does.
    /// </summary>
    [TestMethod]
    public void SerpentineBootsFromTape()
    {
        string path = Path.Join(ExternalTestData.Root, "atari8-media", "tapes", "serpentine (atari 400) (side a).cas");
        if (!File.Exists(path)) { Assert.Inconclusive($"Serpentine's tape isn't at {path}."); }
        AtariTape tape = AtariTape.Load(File.ReadAllBytes(path));
        tape.Blocks.Should().HaveCount(140);

        AtariMachine machine = AtariMachineTests.Machine();
        machine.Cassette.Insert(tape);
        machine.Cassette.Play();
        machine.Keyboard.ConsoleKeys = AtariConsoleKeys.Start;
        machine.RunFor(TimeSpan.FromSeconds(2));
        machine.Keyboard.ConsoleKeys = AtariConsoleKeys.None;
        AtariMachineTests.Type(machine, "\r");
        for (int second = 0; second < 300 && (machine.Cassette.Block < 82 || machine.Cassette.Motor); second += 5)
        {
            machine.RunFor(TimeSpan.FromSeconds(5));
        }

        machine.Cassette.Block.Should().Be(82, "the game's records are in");
        machine.Cassette.Motor.Should().BeFalse("the game stopped the tape");
        machine.RunFor(TimeSpan.FromSeconds(5));
        machine.Processor.Registers.ProgramCounter.Should().BeLessThan(0xC000, "the game runs from RAM");
    }

    /// <summary>
    ///  A <c>.cas</c> file round-trips its blocks, rates and raw tone; a block's bits are a start bit, the byte low bit
    ///  first, and a stop bit; and the WAV has the 410's tones.
    /// </summary>
    [TestMethod]
    public void CasAndWaveFormats()
    {
        AtariTape tape = new(
        [
            new(1000, 600, [0x55, 0x80], Durations: null),
            new(250, 1200, [0x01], Durations: null),
            new(100, 1200, [], [20, 30])
        ],
            "Test");

        AtariTape copy = AtariTape.Load(tape.ToCas());
        copy.Description.Should().Be("Test");
        copy.Blocks.Select(b => (b.Gap, b.Baud)).Should().Equal((1000, 600), (250, 1200), (100, 1200));
        copy.Blocks[0].Data.Should().Equal(0x55, 0x80);
        copy.Blocks[2].Durations.Should().Equal(20, 30);

        AtariTapeBlock block = copy.Blocks[0];
        double bit = 1.0 / 600;
        block.LevelAt(0.5).Should().BeTrue("the gap is mark");
        block.LevelAt(1.0 + (bit * 0.5)).Should().BeFalse("the start bit is space");
        block.LevelAt(1.0 + (bit * 1.5)).Should().BeTrue("$55's bit 0");
        block.LevelAt(1.0 + (bit * 2.5)).Should().BeFalse("$55's bit 1");
        block.LevelAt(1.0 + (bit * 9.5)).Should().BeTrue("the stop bit is mark");
        copy.Blocks[2].LevelAt(0.1 + 0.001).Should().BeFalse("raw tone starts with space");
        copy.Blocks[2].LevelAt(0.1 + 0.003).Should().BeTrue();

        byte[] wave = AtariTapeWave.Write(copy, 44_100);
        wave.AsSpan(0, 4).SequenceEqual("RIFF"u8).Should().BeTrue();
        int crossings = 0;
        for (int i = 1; i < 44_100 / 2; i++)
        {
            short a = BitConverter.ToInt16(wave, 44 + ((i - 1) * 2));
            short b = BitConverter.ToInt16(wave, 44 + (i * 2));
            if ((a < 0) != (b < 0)) { crossings++; }
        }

        (crossings / 2.0 / 0.5).Should().BeApproximately(AtariTapeWave.MarkHertz, 30, "the first half second is mark tone");
    }

    // A tape of a few records, as CSAVE writes them.
    private static AtariTape Records(int baud = 600)
    {
        byte[] bytes = [0x55, 0x55, 0xFC, .. Enumerable.Range(0, 256).Select(value => (byte)value), 0xFF, 0xFF];
        return new([new(3000, baud, bytes, Durations: null), new(250, baud, [0x55, 0x55, 0x00, 0x00], Durations: null)]);
    }

    // The samples of a WAV file changed: a time stretch, noise, and a left channel of other sound.
    private static byte[] Worn(byte[] wave, double speed, double noise, bool stereo)
    {
        WaveFile file = WaveFile.Read(wave);
        int frames = (int)(file.Frames / speed);
        byte[] result = WaveFile.Create((long)frames * (stereo ? 2 : 1), file.SampleRate);
        if (stereo)
        {
            result[22] = 2;
            result[32] = 4;
        }

        Random random = new(410);
        for (int frame = 0; frame < frames; frame++)
        {
            double at = frame * speed;
            int whole = Math.Min((int)at, file.Frames - 2);
            double sample = file.Sample(whole) + ((file.Sample(whole + 1) - file.Sample(whole)) * (at - whole));
            short value = (short)((sample * 0.3) + ((random.NextDouble() - 0.5) * noise));
            if (stereo) { WaveFile.Put(result, frame * 2L, (short)(Math.Sin(frame * 0.1) * 30_000)); }
            WaveFile.Put(result, stereo ? (frame * 2L) + 1 : frame, value);
        }

        return result;
    }

    /// <summary>
    ///  A recording reads back as the bytes on the tape, at the rate they went by at, however it was sampled, and with
    ///  noise, a recorder that ran fast or slow, and a stereo tape's sound on the left.
    /// </summary>
    /// <param name="rate">The sample rate.</param>
    /// <param name="baud">The tape's rate.</param>
    /// <param name="speed">How fast the recorder ran.</param>
    /// <param name="noise">The noise's span, where the tone's is about 9,600.</param>
    /// <param name="stereo">Whether the left channel holds other sound.</param>
    [TestMethod]
    [DataRow(44_100, 600, 1.0, 0.0, false)]
    [DataRow(48_000, 600, 1.0, 0.0, false)]
    [DataRow(22_050, 600, 1.0, 0.0, false)]
    [DataRow(16_000, 600, 1.0, 0.0, false)]
    [DataRow(44_100, 600, 1.05, 4000.0, true)]
    [DataRow(44_100, 600, 0.95, 4000.0, true)]
    [DataRow(44_100, 820, 1.0, 1000.0, false)]
    public void RecordingReadsBack(int rate, int baud, double speed, double noise, bool stereo)
    {
        AtariTape tape = Records(baud);
        AtariTape copy = AtariTapeWave.Read(Worn(AtariTapeWave.Write(tape, rate), speed, noise, stereo));
        copy.Blocks.Count.Should().Be(2);
        for (int i = 0; i < 2; i++)
        {
            copy.Blocks[i].Data.Should().Equal(tape.Blocks[i].Data);
            ((double)copy.Blocks[i].Gap).Should().BeApproximately(tape.Blocks[i].Gap / speed, 5);
            ((double)copy.Blocks[i].Baud).Should().BeApproximately(baud * speed, i == 0 ? 2 : 8);
        }
    }

    /// <summary>
    ///  A stereo tape's left channel is its sound, which plays while the motor runs, from where the tape is, and goes
    ///  where the tape is recorded over.
    /// </summary>
    [TestMethod]
    public void SoundTrackPlays()
    {
        const int Rate = 44_100;

        // Two seconds of 441 Hz a second in, and the data's blocks for a time of their own.
        AtariTape data = new([new(500, 600, [0x55, 0x55, 1, 2, 3], Durations: null), new(4_000, 600, [0x55, 0x55, 4], Durations: null)]);
        WaveFile mono = WaveFile.Read(AtariTapeWave.Write(data, Rate));
        byte[] stereo = WaveFile.Create(mono.Frames * 2L, Rate);
        stereo[22] = 2;
        stereo[32] = 4;
        for (int frame = 0; frame < mono.Frames; frame++)
        {
            double tone = frame is >= Rate and < 3 * Rate ? Math.Sin(frame * 2 * Math.PI / 100) * 24_000 : 0;
            WaveFile.Put(stereo, frame * 2L, (short)tone);
            WaveFile.Put(stereo, (frame * 2L) + 1, (short)mono.Sample(frame));
        }

        AtariTapeWave.Read(AtariTapeWave.Write(data, Rate)).Sound.Should().BeNull("a mono recording is the data's");
        byte[] twice = [.. stereo];
        for (int frame = 0; frame < mono.Frames; frame++)
        {
            // Quieter, and two samples late, as with the head at an angle.
            WaveFile.Put(twice, frame * 2L, (short)(mono.Sample(Math.Max(0, frame - 2)) * 0.5));
        }

        AtariTapeWave.Read(twice).Sound.Should().BeNull("both channels are the data's");
        AtariTape tape = AtariTapeWave.Read(stereo);
        AtariTapeSound sound = tape.Sound.Should().BeOfType<AtariTapeSound>().Subject;
        sound.SampleRate.Should().Be(22_050);
        sound.Duration.Should().BeApproximately(tape.Duration + 0.5, 0.05);

        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        AtariMachineTests.RunToReady(machine);
        machine.Cassette.Insert(tape);
        machine.Cassette.Play();
        PeakAudioSink sink = new();
        machine.Audio.Sink = sink;
        Peak(0.2);
        Peak(0.5).Should().BeLessThan(0.01f, "the motor is off");

        Motor(on: true);
        Peak(0.9).Should().BeLessThan(0.01f);
        Peak(0.2);
        Peak(1.8).Should().BeApproximately(0.2f * 24_000 / 32_768, 0.02f);
        Motor(on: false);
        Peak(0.1);
        Peak(0.5).Should().BeLessThan(0.01f);

        // Rewound with the motor on, it plays from the start.
        Motor(on: true);
        machine.Cassette.Rewind();
        Peak(0.1);
        Peak(0.8).Should().BeLessThan(0.01f);
        Peak(0.4).Should().BeGreaterThan(0.1f);

        // The recording starts at the first block's end, or the second's start.
        machine.Cassette.Stop();
        tape.Record(1, []);
        tape.Sound.Should().NotBeNull();
        tape.Sound.Duration.Should().BeApproximately(tape.Blocks[0].Duration, 0.001);
        tape.Record(0, []);
        tape.Sound.Should().BeNull();

        // The motor as the PIA's CA2 drives it: PACTL $34 on, $3C off.
        void Motor(bool on) => machine.Bus.Write(0xD302, on ? (byte)0x34 : (byte)0x3C);

        float Peak(double seconds)
        {
            machine.RunFor(TimeSpan.FromSeconds(seconds));
            machine.Audio.Flush();
            return sink.Take();
        }
    }

    /// <summary>
    ///  What isn't bytes at one rate reads back as the lengths of its tones, to the end of the recording.
    /// </summary>
    [TestMethod]
    public void RecordingOfToneReadsBack()
    {
        ushort[] durations = [20, 30, 100, 40, 65_535, 0, 5_000];
        AtariTape copy = AtariTapeWave.Read(AtariTapeWave.Write(new([new(500, 600, [], durations)])));
        AtariTapeBlock block = copy.Blocks.Should().ContainSingle().Subject;
        block.Data.Should().BeEmpty();
        ushort[] read = block.Durations ?? [];
        read.Length.Should().Be(durations.Length);
        for (int i = 0; i < read.Length; i++) { ((int)read[i]).Should().BeCloseTo(durations[i], 2); }
        ((double)block.Gap).Should().BeApproximately(500, 1);

        // A blank tape's recording is a blank tape, and silence is only its length.
        AtariTapeWave.Read(AtariTapeWave.Write(new())).Blocks.Should().BeEmpty();
        AtariTapeWave.Read(WaveFile.Create(88_200, 44_100)).Blocks.Should().ContainSingle().Which.Gap.Should().Be(1500);
        Action low = () => AtariTapeWave.Read(WaveFile.Create(8_000, 8_000));
        low.Should().Throw<InvalidDataException>().WithMessage("*8,000 samples*");
    }

    /// <summary>
    ///  The shortest run said to read back does, of either tone, wherever its samples fall, at the lowest rate and at the
    ///  usual one.
    /// </summary>
    /// <param name="rate">Samples a second.</param>
    [TestMethod]
    [DataRow(AtariTapeWave.MinimumRate)]
    [DataRow(44_100)]
    public void ShortestToneReadsBack(int rate)
    {
        for (ushort length = 20; length < 40; length++)
        {
            ushort[] durations = [length, AtariTapeWave.ShortestTone, 33, length, AtariTapeWave.ShortestTone, 27, 40];
            AtariTape copy = AtariTapeWave.Read(AtariTapeWave.Write(new([new(100, 600, [], durations)]), rate));
            ushort[] read = copy.Blocks[0].Durations ?? [];
            read.Should().HaveCount(durations.Length);
            for (int i = 0; i < read.Length; i++)
            {
                Math.Abs(read[i] - durations[i]).Should().BeLessThanOrEqualTo(1);
            }
        }
    }

    /// <summary>
    ///  Noise just after a record leaves its bytes as they are and is kept as tone.
    /// </summary>
    [TestMethod]
    public void NoiseAfterARecordIsKeptApart()
    {
        AtariTape tape = new([Records().Blocks[0], new(2, 600, [], [6])]);
        AtariTape copy = AtariTapeWave.Read(AtariTapeWave.Write(tape));
        copy.Blocks.Count.Should().Be(2);
        copy.Blocks[0].Data.Should().Equal(tape.Blocks[0].Data);
        copy.Blocks[1].Gap.Should().BeInRange(1, 4);
        copy.Blocks[1].Durations.Should().ContainSingle();
    }

    /// <summary>
    ///  A commercial tape goes to a recording and back with every byte.
    /// </summary>
    /// <param name="name">The tape.</param>
    [TestMethod]
    [DataRow("serpentine (atari 400) (side a).cas")]
    [DataRow("zaxxon (1983, datasoft, inc.).cas")]
    public void CommercialTapesSurviveARecording(string name)
    {
        string path = Path.Join(ExternalTestData.Root, "atari8-media", "tapes", name);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        AtariTape tape = AtariTape.Load(File.ReadAllBytes(path));
        AtariTape copy = AtariTapeWave.Read(AtariTapeWave.Write(tape));
        copy.Blocks.SelectMany(block => block.Data).Should().Equal(tape.Blocks.SelectMany(block => block.Data));
        copy.Duration.Should().BeApproximately(tape.Duration, 0.1);
    }

    /// <summary>
    ///  Turbo chunks play as their pulses and are written back as they were.
    /// </summary>
    [TestMethod]
    public void TurboChunksPlay()
    {
        // 10 kHz, falling first, high bit first: two pulses of 4 after 5 ms, $A0 with 0 as 2 and 1 as 6, and three states.
        byte[] first =
        [
            .. "FUJI"u8, 1, 0, 0, 0, (byte)'T',
            .. "pwms"u8, 2, 0, 5, 0, 0x10, 0x27,
            .. "pwmc"u8, 3, 0, 5, 0, 4, 2, 0,
            .. "pwmd"u8, 1, 0, 2, 6, 0xA0,
            .. "pwml"u8, 6, 0, 0, 0, 10, 0, 20, 0, 5, 0
        ];

        // Rising first, low bit first.
        byte[] second = [.. "pwms"u8, 2, 0, 2, 0, 0x10, 0x27, .. "pwmd"u8, 1, 0, 2, 6, 0x01];
        byte[] cas = [.. first, .. second];
        AtariTape tape = AtariTape.Load(cas);
        tape.ToCas().Should().Equal(cas);
        tape.Blocks.Count.Should().Be(4);

        Levels(tape.Blocks[0]).Should().Equal((true, 50), (false, 2), (true, 2), (false, 2), (true, 2));
        Levels(tape.Blocks[1]).Should().Equal(
            (false, 3), (true, 3), (false, 1), (true, 1), (false, 3), (true, 3),
            (false, 1), (true, 1), (false, 1), (true, 1), (false, 1), (true, 1), (false, 1), (true, 1), (false, 1), (true, 1));

        Levels(tape.Blocks[2]).Should().Equal((false, 10), (true, 20), (false, 5));
        Levels(tape.Blocks[3])[..4].Should().Equal((true, 3), (false, 3), (true, 1), (false, 1));

        Action early = () => AtariTape.Load(cas.AsSpan(0, 9).ToArray().Concat(first[19..]).ToArray());
        early.Should().Throw<InvalidDataException>().WithMessage("*pwms*");

        // The changes of level, with each one's length in tenths of a millisecond.
        static (bool Level, int Tenths)[] Levels(AtariTapeBlock block)
        {
            List<(bool, int)> levels = [];
            double at = 0;
            while (at < block.Duration - 1e-9)
            {
                bool level = block.LevelAt(at + 1e-7, out double until);
                levels.Add((level, (int)Math.Round((until - at) * 10_000)));
                at = until;
            }

            return [.. levels];
        }
    }

    /// <summary>
    ///  A turbo tape's pulses read back from a recording at their lengths, between the records of the loader before them and
    ///  those after, however it was sampled, and with noise and a recorder that ran fast or slow.
    /// </summary>
    /// <param name="rate">The sample rate.</param>
    /// <param name="fallsFirst">Whether a pulse falls first.</param>
    /// <param name="speed">How fast the recorder ran.</param>
    /// <param name="noise">The noise's span, where the pulses' is about 9,600.</param>
    /// <param name="zero">A 0's pulse, in fortieths of a millisecond.</param>
    [TestMethod]
    [DataRow(44_100, false, 1.0, 0.0, 10)]
    [DataRow(44_100, true, 1.0, 0.0, 10)]
    [DataRow(96_000, true, 1.0, 0.0, 10)]
    [DataRow(22_050, false, 1.0, 700.0, 10)]
    [DataRow(44_100, false, 1.05, 700.0, 10)]
    [DataRow(48_000, true, 0.95, 700.0, 10)]
    [DataRow(96_000, false, 1.0, 0.0, 8)]
    [DataRow(44_100, true, 1.0, 0.0, 6)]
    public void TurboRecordingReadsBack(int rate, bool fallsFirst, double speed, double noise, int zero)
    {
        // A pilot of 0.8 ms pulses, a short one, and bits, 0.55 ms for a 1, with runs of 0s in the middle and at the end.
        // 0s of 0.2 ms, 8 units, are as the mark tone's.
        const int Unit = 40_000;
        AtariTurboSettings settings = new(Unit, fallsFirst, HighBitFirst: true);
        byte[] bytes = [0x00, 0xFF, 0xA5, .. new byte[100], .. Enumerable.Range(0, 256).Select(value => (byte)value), .. new byte[40]];
        AtariTurboSignal pilot = new(AtariTurboKind.Signals, settings, [32, 0xE8, 0x03, 16, 1, 0]);
        AtariTurboSignal data = new(AtariTurboKind.Bytes, settings, bytes, zeroLength: (byte)zero, oneLength: 22);
        AtariTurboSignal silence = new(AtariTurboKind.States, settings, []);
        AtariTape tape = Records();
        tape = new(
        [
            .. tape.Blocks,
            new(700, 600, [], Durations: null, pilot),
            new(0, 600, [], Durations: null, data),
            new(100, 600, [], Durations: null, silence),
            .. tape.Blocks
        ]);

        AtariTape copy = AtariTapeWave.Read(Worn(AtariTapeWave.Write(tape, rate), speed, noise, stereo: false));

        // The noise before the pilot, where there is no tone, reads as tones.
        if (noise == 0) { copy.Blocks.Count.Should().Be(5); }
        AtariTapeBlock[] records = [.. copy.Blocks.Where(record => record.Data.Length != 0)];
        records.Select(record => record.Data).Should().BeEquivalentTo(
            [.. tape.Blocks.Where(record => record.Turbo is null).Select(record => record.Data)],
            options => options.WithStrictOrdering());

        copy.Duration.Should().BeApproximately(tape.Duration / speed, 0.01);

        AtariTapeBlock block = copy.Blocks.Single(item => item.Turbo is not null);
        copy.Blocks.TakeWhile(item => item != block).Sum(item => item.Duration).Should().BeApproximately(
            ((tape.Blocks[0].Duration + tape.Blocks[1].Duration + 0.7) / speed) - (block.Gap / 1000.0),
            0.003);

        List<(bool Level, double Length)> halves = [];
        for (double at = block.Gap / 1000.0; at < block.Duration - 1e-9;)
        {
            bool level = block.LevelAt(at + 1e-7, out double until);
            halves.Add((level, (until - at) * speed * Unit));
            at = until;
        }

        halves.Count.Should().Be((1001 + (bytes.Length * 8)) * 2);
        halves[0].Level.Should().Be(!fallsFirst);
        List<byte> read = [];
        for (int half = 2002; half < halves.Count; half += 16)
        {
            int value = 0;
            for (int bit = 0; bit < 16; bit += 2)
            {
                double pulse = halves[half + bit].Length + halves[half + bit + 1].Length;
                value = (value << 1) | (pulse > (zero + 22) / 2.0 ? 1 : 0);
            }

            read.Add((byte)value);
        }

        read.Should().Equal(bytes);
        halves.Take(2000).Should().OnlyContain(half => Math.Abs(half.Length - 16) < 3);
        AtariTape.Load(copy.ToCas()).Duration.Should().BeApproximately(copy.Duration, 0.0001);
    }

    /// <summary>
    ///  The last bits of a turbo block that ends the tape read back, though they are as short as the tone after it.
    /// </summary>
    /// <param name="rate">The sample rate.</param>
    /// <param name="zero">A 0's pulse, in fortieths of a millisecond.</param>
    [TestMethod]
    [DataRow(44_100, 6)]
    [DataRow(48_000, 8)]
    public void TurboBlockEndsTheTape(int rate, int zero)
    {
        AtariTurboSettings settings = new(40_000, FallsFirst: false, HighBitFirst: true);
        byte[] bytes = [.. Enumerable.Repeat((byte)0xA5, 40), .. new byte[8]];
        AtariTurboSignal data = new(AtariTurboKind.Bytes, settings, bytes, (byte)zero, oneLength: 22);
        AtariTape tape = new([new(100, 600, [], Durations: null, data)]);
        AtariTapeBlock block = AtariTapeWave.Read(AtariTapeWave.Write(tape, rate)).Blocks[0];
        (block.Turbo?.Data.Length ?? 0).Should().Be(bytes.Length * 8 * 2 * 2, "a bit is two halves of two bytes");
        block.Duration.Should().BeApproximately(tape.Duration, 0.001);
    }

    /// <summary>
    ///  Neither hum before a tape's data, nor a slow and noisy recording of records of zeros, is taken for turbo.
    /// </summary>
    [TestMethod]
    public void TonesAndHumAreNotTurbo()
    {
        AtariTape zeros = new([new(3000, 600, [0x55, 0x55, .. new byte[200]], Durations: null)]);
        AtariTape copy = AtariTapeWave.Read(Worn(AtariTapeWave.Write(zeros, 22_050), 0.92, 4000, stereo: false));
        copy.Blocks.Any(block => block.Turbo is not null).Should().BeFalse();
        copy.Blocks[0].Data.Should().Equal(zeros.Blocks[0].Data);

        // Two seconds of 50 Hz at a quarter of the tones' strength.
        const int Rate = 44_100;
        WaveFile tape = WaveFile.Read(AtariTapeWave.Write(Records(), Rate));
        byte[] hum = WaveFile.Create(tape.Frames + (2L * Rate), Rate);
        for (int frame = 0; frame < 2 * Rate; frame++)
        {
            WaveFile.Put(hum, frame, (short)(Math.Sin(frame * 100 * Math.PI / Rate) * 4_000));
        }

        for (int frame = 0; frame < tape.Frames; frame++)
        {
            WaveFile.Put(hum, (2L * Rate) + frame, (short)tape.Sample(frame));
        }

        copy = AtariTapeWave.Read(hum);
        copy.Blocks.Any(block => block.Turbo is not null).Should().BeFalse();
    }

    /// <summary>
    ///  The codec tells the two formats apart and says what a recording loses.
    /// </summary>
    [TestMethod]
    public void CodecReadsAndWritesBoth()
    {
        AtariTape tape = Records();
        tape.Description = "Test";
        new AtariTapeCodec().Encode(tape.Snapshot()).IsLossless.Should().BeTrue();
        EncodedImage wave = new AtariTapeCodec("WAV").Encode(tape.Snapshot());
        wave.Losses.Should().ContainSingle().Which.Should().Contain("description");
        (AtariTape copy, AtariTapeCodec codec, bool losesSound) = AtariTapeCodec.Load(wave.Bytes);
        losesSound.Should().BeFalse();
        codec.Format.Should().Be("WAV");
        copy.Blocks[0].Data.Should().Equal(tape.Blocks[0].Data);
        AtariTapeCodec.Load(tape.ToCas()).Codec.Format.Should().Be("CAS");

        // Without a description a recording loses nothing, but for tones too short to read back.
        tape.Description = "";
        new AtariTapeCodec("WAV").Encode(tape.Snapshot()).IsLossless.Should().BeTrue();
        AtariTape tones = new([new(100, 600, [], [40, 2, 40])]);
        new AtariTapeCodec("WAV").Encode(tones.Snapshot()).Losses.Should().ContainSingle().Which.Should().Contain("0.4 ms");
        AtariTape fast = new([new(100, 2500, [0x55, 0x55, 0xFC, 0x12], Durations: null)]);
        wave = new AtariTapeCodec("WAV").Encode(fast.Snapshot());
        wave.IsLossless.Should().BeTrue();
        AtariTapeCodec.Load(wave.Bytes).Tape.Blocks[0].Data.Should().Equal(fast.Blocks[0].Data);
        fast = new([new(100, 19_200, [0x55, 0x55, 0xFC, 0x12], Durations: null)]);
        new AtariTapeCodec("WAV").Encode(fast.Snapshot()).Losses.Should().ContainSingle().Which.Should().Contain("2500 baud");
    }
}
