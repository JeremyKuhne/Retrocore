// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using System.Buffers.Binary;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer's <c>.wav</c> cassettes: recordings made here from known <c>.cas</c> tapes, as sine waves in
///  every common format and with a real recording's faults, play through the comparator to Color BASIC's own CLOAD
///  and CLOADM on a CoCo 2 and a CoCo 3; the motor moves them; and tapes save as <c>.cas</c> or <c>.wav</c>.
/// </summary>
[TestClass]
public class CocoWaveTapeTests
{
    private static readonly byte[] s_program = [.. Enumerable.Range(0, 300).Select(i => (byte)((i * 37) ^ (i >> 3)))];

    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context) =>
        s_root = Directory.CreateDirectory(Path.Join(Path.GetTempPath(), $"retrocore-coco-wav-{Environment.ProcessId}")).FullName;

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  CLOADM reads a machine-language program from a recording in each common format, on a CoCo 2 and a CoCo 3.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rate">The samples a second.</param>
    /// <param name="bits">The bits a sample, 8 or 16.</param>
    /// <param name="channels">The channels; with two, the tape is on the right.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2, 44100, 16, 1)]
    [DataRow(CocoModel.Coco2, 22050, 8, 1)]
    [DataRow(CocoModel.Coco2, 48000, 16, 2)]
    [DataRow(CocoModel.Coco2, 11025, 8, 2)]
    [DataRow(CocoModel.Coco3, 44100, 16, 1)]
    [DataRow(CocoModel.Coco3, 22050, 8, 2)]
    public void CloadmReadsARecording(CocoModel model, int rate, int bits, int channels)
    {
        CocoWaveFaults faults = new()
        {
            Rate = rate,
            Bits = bits,
            Channels = channels,
        };

        byte[] wave = Recording(Program(), faults);
        CocoMachine machine = Boot(model);
        machine.Cassette.Play(new WaveTape(wave), "test.wav");
        CloadmShouldRead(machine);
    }

    /// <summary>
    ///  A real recording's faults: the tape running fast or slow, the speed wandering, a DC offset, noise, the signal
    ///  upside down and quiet. The coupling capacitor and the comparator's hysteresis take the offset and the noise,
    ///  and Color BASIC times the cycles itself, so it reads through the rest.
    /// </summary>
    /// <param name="stretch">How much longer the tape takes than it should.</param>
    /// <param name="wander">How far the speed wanders either way, as a fraction.</param>
    /// <param name="offset">The DC offset, as a fraction of full scale.</param>
    /// <param name="noise">The noise's peak, as a fraction of the signal's.</param>
    /// <param name="inverted">Whether the signal is upside down.</param>
    /// <param name="volume">The signal's peak, as a fraction of full scale.</param>
    [TestMethod]
    [DataRow(1.08, 0.0, 0.0, 0.0, false, 0.6)]
    [DataRow(0.92, 0.0, 0.0, 0.0, false, 0.6)]
    [DataRow(0.95, 0.0, 0.0, 0.0, false, 0.6)]
    [DataRow(1.0, 0.04, 0.0, 0.0, false, 0.6)]
    [DataRow(1.0, 0.0, 0.3, 0.0, false, 0.5)]
    [DataRow(1.0, 0.0, 0.0, 0.25, false, 0.6)]
    [DataRow(1.0, 0.0, 0.0, 0.0, true, 0.6)]
    [DataRow(1.05, 0.02, -0.2, 0.15, true, 0.1)]
    public void CloadmReadsThroughARecordingsFaults(double stretch, double wander, double offset, double noise, bool inverted, double volume)
    {
        byte[] wave = Recording(Program(), new CocoWaveFaults
        {
            Stretch = stretch,
            Wander = wander,
            Offset = offset,
            Noise = noise,
            Inverted = inverted,
            Volume = volume,
        });

        CocoMachine machine = Boot(CocoModel.Coco2);
        machine.Cassette.Play(new WaveTape(wave), "test.wav");
        CloadmShouldRead(machine);
    }

    /// <summary>
    ///  CLOAD reads a BASIC program that CSAVE wrote, from the recording of it, on a CoCo 2 and a CoCo 3.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void CloadReadsACsaveFromItsRecording(CocoModel model)
    {
        CocoMachine machine = Boot(model);
        CocoMachineTests.Type(machine, "10 print \"from wav\"\r");
        CassetteImage tape = new();
        machine.Cassette.Record(tape, "test.cas");
        CocoMachineTests.Type(machine, "csave \"wav\"\r");
        RunSeconds(machine, 8);
        machine.Cassette.Eject();

        CocoMachineTests.Type(machine, "new\r");
        CocoWaveFaults faults = new()
        {
            Noise = 0.1,
            Stretch = 1.03,
        };

        machine.Cassette.Play(new WaveTape(Recording(tape, faults)), "test.wav");
        CocoMachineTests.Type(machine, "cload\r");
        RunSeconds(machine, 10);
        CocoMachineTests.Type(machine, "run\r");
        CocoMachineTests.Screen(machine).Should().Contain("F WAV").And.Contain("FROM WAV").And.NotContain("I/O ERROR");
    }

    /// <summary>
    ///  A recording moves only while PIA 1's CA2 closes the motor relay: with it open the input rests and the tape
    ///  stays where it is; with it closed the input follows the samples; and CLOADM opens it when it is done, leaving
    ///  the tape where the program ended.
    /// </summary>
    [TestMethod]
    public void TheMotorMovesARecording()
    {
        CocoCassette cassette = new();
        byte[] wave = Recording(Program(), new CocoWaveFaults());
        WaveTape recording = new(wave);
        cassette.Play(recording);
        cassette.Length.Should().Be(recording.Frames);
        for (int i = 0; i < 100_000; i++) { cassette.Tick(8, motor: false, dac: 0); }
        cassette.Position.Should().Be(0, "the motor is off");
        cassette.Input.Should().BeTrue("the input rests high until the tape moves");

        // Past the half second of silence before the leader.
        int changes = 0;
        bool last = cassette.Input;
        for (int i = 0; i < 200_000; i++)
        {
            cassette.Tick(8, motor: true, dac: 0);
            if (cassette.Input != last) { changes++; }
            last = cassette.Input;
        }

        cassette.Position.Should().BeGreaterThan(0);
        changes.Should().BeGreaterThan(100, "the leader's cycles reach the input");
        cassette.AtEnd.Should().BeFalse();

        CocoMachine machine = Boot(CocoModel.Coco2);
        machine.Cassette.Play(recording, "test.wav");
        machine.Cassette.Transport.Position.Should().Be(0);
        CloadmShouldRead(machine);
        machine.Bus.CassetteMotor.Should().BeFalse("CLOADM stops the motor when it is done");
        long stopped = machine.Cassette.Transport.Position;
        stopped.Should().BeGreaterThan(0).And.BeLessThan(machine.Cassette.Transport.Length);
        RunSeconds(machine, 1);
        machine.Cassette.Transport.Position.Should().Be(stopped, "the tape stays where the motor stopped it");
        machine.Cassette.Activity.Should().Be(DeviceActivity.Idle);
    }

    /// <summary>
    ///  A tape written as sound and read back through the comparator gives back its bytes, and a recording CLOADM
    ///  reads saves as the blocks it holds.
    /// </summary>
    [TestMethod]
    public void TapesConvertBothWays()
    {
        CassetteImage tape = Program();
        byte[] square = CocoTapeCodec.ToWave(tape);
        WaveFile file = WaveFile.Read(square);
        file.SampleRate.Should().Be(CocoTapeCodec.SampleRate);
        file.Channels.Should().Be(1);
        CocoTapeCodec.ToCas(new WaveTape(square)).Should().Equal(tape.Bytes);

        // A sine recording with faults reads back to the same blocks.
        CocoWaveFaults faults = new()
        {
            Noise = 0.2,
            Offset = 0.2,
            Stretch = 1.05,
            Rate = 22050,
            Bits = 8,
        };

        byte[] noisy = Recording(tape, faults);
        CocoTapeCodec.ToCas(new WaveTape(noisy)).Should().Equal(tape.Bytes);

        EncodedImage wave = new CocoTapeCodec("wav").Encode(tape.Snapshot());
        wave.IsLossless.Should().BeTrue();
        wave.Bytes.Should().Equal(square);
        EncodedImage cas = new CocoTapeCodec(".CAS").Encode(new WaveTape(noisy).Snapshot());
        cas.IsLossless.Should().BeFalse("a CAS keeps only the blocks");
        cas.Bytes.Should().Equal(tape.Bytes);
        new CocoTapeCodec("CAS").Encode(tape.Snapshot()).Bytes.Should().Equal(tape.Bytes);
        new CocoTapeCodec("WAV").Encode(new WaveTape(noisy).Snapshot()).Bytes.Should().Equal(noisy);
        ((Action)(() => _ = new CocoTapeCodec("tap"))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The debug host puts a WAV file in as a recording, whatever its name, shows it as a locked WAV, saves it as
    ///  <c>.cas</c> only with its loss accepted, and records to a <c>.wav</c> path as the sound the tape plays; a
    ///  CAS tape saves as a <c>.wav</c> that plays back.
    /// </summary>
    [TestMethod]
    public void TheDebugHostTakesAndSavesRecordings()
    {
        CocoDebugTarget target = new(Boot(CocoModel.Coco2));
        CocoCassetteDrive drive = target.BootDeck;
        drive.Info.Formats.Should().Contain("wav");
        drive.Info.SaveFormats.Should().Contain(["cas", "wav"]);

        byte[] wave = Recording(Program(), new CocoWaveFaults { Noise = 0.05 });
        string path = Path.Join(s_root, $"named-{Guid.NewGuid():N}.cas.bak");
        File.WriteAllBytes(path, wave);
        Act(target, drive, "insert", At(path)).Should().BeNull();
        drive.Recording.Should().NotBeNull("a WAV file is a recording, whatever its name");
        drive.Tape.Should().BeNull();
        (drive.Media?.Format).Should().Be("WAV");
        (drive.Media?.WriteProtected).Should().BeTrue();
        drive.Transport.Length.Should().Be((drive.Recording ?? throw new AssertFailedException("No recording.")).Frames);

        string cas = Path.Join(s_root, $"saved-{Guid.NewGuid():N}.cas");
        (Act(target, drive, "save", At(cas))?.String("outcome")).Should().Be("losses");
        JsonObject accepted = At(cas);
        accepted["acceptLosses"] = true;
        (Act(target, drive, "save", accepted)?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(cas).Should().Equal(Program().Bytes);
        (drive.Media?.Format).Should().Be("CAS", "the recording now comes from the .cas");

        // A lossy save leaves the recording changed against the .cas, so eject holds it back.
        (drive.Media?.Changed).Should().BeTrue("the .cas does not hold all of the recording");
        (Act(target, drive, "eject", [])?.String("outcome")).Should().Be("changed");

        // The .cas saved from it loads in another machine, and saves again as a .wav that is a recording CLOADM reads.
        target = new(Boot(CocoModel.Coco2));
        drive = target.BootDeck;
        Act(target, drive, "insert", At(cas));
        drive.Tape.Should().NotBeNull();
        string again = Path.Join(s_root, $"again-{Guid.NewGuid():N}.wav");
        (Act(target, drive, "save", At(again))?.String("outcome")).Should().Be("saved");
        WaveFile.IsWave(File.ReadAllBytes(again)).Should().BeTrue();
        Act(target, drive, "insert", At(again));
        CloadmShouldRead(target.Machine);

        // A recording to a .wav path writes the sound of what CSAVEM records.
        string recorded = Path.Join(s_root, $"recorded-{Guid.NewGuid():N}.wav");
        Act(target, drive, "record", At(recorded));
        WaveFile.IsWave(File.ReadAllBytes(recorded)).Should().BeTrue("the blank recording is written as a WAV");
        (drive.Media?.Format).Should().Be("WAV");
        CocoMachineTests.Type(target.Machine, "csavem \"m\",&h3000,&h3010,&h3000\r");
        RunSeconds(target.Machine, 8);
        (Act(target, drive, "save", [])?.String("outcome")).Should().Be("saved");
        byte[] bytes = CocoTapeCodec.ToCas(new WaveTape(File.ReadAllBytes(recorded)));
        bytes.Should().Equal((drive.Tape ?? throw new AssertFailedException("No tape.")).Bytes, "the saved sound reads back to what was recorded");
        bytes.Length.Should().BeGreaterThan(128 + 20);
    }

    /// <summary>
    ///  A recording saved as <c>.cas</c> is changed against it, so the journal keeps it; the next launch puts the
    ///  recording back, changed and from the <c>.cas</c>, and saving it there again keeps it changed and kept, since a
    ///  <c>.cas</c> never holds all of it.
    /// </summary>
    [TestMethod]
    public void ARecordingSavedAsCasComesBackFromTheJournal()
    {
        string id = $"test-{Guid.NewGuid():N}";
        CocoDebugTarget target = new(Boot(CocoModel.Coco2));
        CocoCassetteDrive drive = target.BootDeck;
        byte[] wave = Recording(Program(), new CocoWaveFaults());
        string path = Path.Join(s_root, $"journal-{Guid.NewGuid():N}.wav");
        File.WriteAllBytes(path, wave);
        Act(target, drive, "insert", At(path));
        string cas = Path.Join(s_root, $"journal-{Guid.NewGuid():N}.cas");
        JsonObject accepted = At(cas);
        accepted["acceptLosses"] = true;
        (Act(target, drive, "save", accepted)?.String("outcome")).Should().Be("saved");
        (drive.Media?.Changed).Should().BeTrue();

        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The journal is taken.");
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);

        CocoDebugTarget next = new(Boot(CocoModel.Coco2));
        RecoveryJournal again = RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The journal is taken.");
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        CocoCassetteDrive back = next.BootDeck;
        (back.Recording ?? throw new AssertFailedException("No recording.")).Snapshot().Image.ToArray().Should().Equal(wave);
        (back.Media?.Changed).Should().BeTrue();
        (back.Media?.Label).Should().Be(cas);
        (back.Media?.Format).Should().Be("CAS");
        (Act(next, back, "save", accepted)?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(cas).Should().Equal(Program().Bytes);
        again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
        (back.Media?.Changed).Should().BeTrue();
        (JsonNode.Parse(File.ReadAllText(Path.Join(RecoveryJournal.Root, id, "journal.json")))?["disks"]?.AsArray()).Should().ContainSingle();
        Directory.Delete(Path.Join(RecoveryJournal.Root, id), recursive: true);
    }

    private static CassetteImage Program() => new(CocoTape.Write("WAVE", 0x3000, s_program, 0x3000));

    private static void CloadmShouldRead(CocoMachine machine)
    {
        for (int i = 0; i < s_program.Length; i++) { machine.Bus.Write((ushort)(0x3000 + i), 0); }
        CocoMachineTests.Type(machine, "cloadm\r");
        RunSeconds(machine, 10);
        CocoMachineTests.Screen(machine).Should().ContainEquivalentOf("F WAVE").And.NotContain("I/O ERROR").And.NotContain("IO ERROR");
        Enumerable.Range(0, s_program.Length).Select(offset => machine.Bus.Peek((ushort)(0x3000 + offset))).Should().Equal(s_program);
    }

    /// <summary>
    ///  Starts a machine and runs it to its prompt.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The machine.</returns>
    internal static CocoMachine Boot(CocoModel model)
    {
        CocoMachine machine = model == CocoModel.Coco3
            ? CocoMachineTests.Create(CocoModel.Coco3, 0, 0, 128)
            : CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);

        machine.Run((ulong)(2 * CocoTiming.ClockHertz));
        return machine;
    }

    /// <summary>
    ///  Runs a machine, with its tape at the speed it plays.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="seconds">How long in its time.</param>
    internal static void RunSeconds(CocoMachine machine, double seconds)
    {
        CocoDebugTarget target = new(machine);
        ulong start = target.CycleCount;
        ulong cycles = (ulong)(seconds * CocoTiming.ClockHertz);
        MediaRun.Until(target, () => target.CycleCount - start >= cycles, cycles, "CoCo WAV cassette", tape: MediaSpeed.Normal);
    }

    // Acts on a device as the debug session does: the host first, then the machine when the host leaves it to it.
    private static JsonObject? Act(CocoDebugTarget target, IDevice device, string action, JsonObject args)
    {
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => target.DeviceAction(device, what, with));
        if (answer is null) { target.DeviceAction(device, action, args); }
        return answer;
    }

    private static JsonObject At(string path) => new() { ["path"] = path };

    /// <summary>
    ///  Makes a recording of a tape as a recorder would play it: each half cycle of the square wave the cassette plays
    ///  becomes half a sine of its length, the silences stay silent, and then the faults go in. With two channels the
    ///  tape is on the right and the left holds only the offset.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="faults">The faults, and the recording's format.</param>
    /// <returns>The WAV file.</returns>
    internal static byte[] Recording(CassetteImage tape, CocoWaveFaults faults)
    {
        byte[] square = CocoTapeCodec.ToWave(tape);
        WaveFile source = WaveFile.Read(square);
        List<(int Level, int Length)> runs = [];
        for (int frame = 0; frame < source.Frames; frame++)
        {
            int level = Math.Sign(source.Sample(frame));
            if (runs.Count > 0 && runs[^1].Level == level)
            {
                runs[^1] = (level, runs[^1].Length + 1);
            }
            else
            {
                runs.Add((level, 1));
            }
        }

        Random random = new(1234);
        List<double> samples = [];
        double time = 0;
        double written = 0;
        foreach ((int level, int length) in runs)
        {
            // The speed wanders slowly, a cycle every two seconds.
            double speed = faults.Stretch * (1 + (faults.Wander * Math.Sin(time * Math.PI)));
            double seconds = (double)length / source.SampleRate * speed;
            double start = time;
            time += seconds;
            for (; written < time * faults.Rate; written++)
            {
                double at = (written / faults.Rate) - start;
                double value = level * Math.Sin(Math.PI * Math.Clamp(at / seconds, 0, 1)) * (faults.Inverted ? -1 : 1);
                samples.Add(value);
            }
        }

        int width = faults.Bits / 8;
        byte[] wave = new byte[44 + (samples.Count * faults.Channels * width)];
        Span<byte> span = wave;
        "RIFF"u8.CopyTo(span);
        BinaryPrimitives.WriteInt32LittleEndian(span[4..], wave.Length - 8);
        "WAVEfmt "u8.CopyTo(span[8..]);
        BinaryPrimitives.WriteInt32LittleEndian(span[16..], 16);
        BinaryPrimitives.WriteInt16LittleEndian(span[20..], 1);
        BinaryPrimitives.WriteInt16LittleEndian(span[22..], (short)faults.Channels);
        BinaryPrimitives.WriteInt32LittleEndian(span[24..], faults.Rate);
        BinaryPrimitives.WriteInt32LittleEndian(span[28..], faults.Rate * faults.Channels * width);
        BinaryPrimitives.WriteInt16LittleEndian(span[32..], (short)(faults.Channels * width));
        BinaryPrimitives.WriteInt16LittleEndian(span[34..], (short)faults.Bits);
        "data"u8.CopyTo(span[36..]);
        BinaryPrimitives.WriteInt32LittleEndian(span[40..], samples.Count * faults.Channels * width);
        int offset = 44;
        foreach (double signal in samples)
        {
            for (int channel = 0; channel < faults.Channels; channel++)
            {
                bool tapeHere = channel == faults.Channels - 1;
                double noise = tapeHere ? faults.Noise * ((random.NextDouble() * 2) - 1) : 0;
                double value = ((tapeHere ? signal + noise : 0) * faults.Volume) + faults.Offset;
                int sample = (int)Math.Clamp(Math.Round(value * 32767), short.MinValue, short.MaxValue);
                if (width == 1)
                {
                    span[offset] = (byte)((sample >> 8) + 128);
                }
                else
                {
                    BinaryPrimitives.WriteInt16LittleEndian(span[offset..], (short)sample);
                }

                offset += width;
            }
        }

        return wave;
    }
}
