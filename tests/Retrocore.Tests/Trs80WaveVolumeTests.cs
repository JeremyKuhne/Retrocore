// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a recording of a TRS-80's tape, and tapes made into sound and back.
/// </summary>
[TestClass]
public class Trs80WaveVolumeTests
{
    // With zeros enough for a leader and a sync byte, first one that is not in line with the bytes.
    private static readonly byte[] s_code =
    [
        // What sounds like zeros and a sync byte at 250 baud when it is recorded at 1500, in the first block.
        .. Enumerable.Repeat((byte)0xFF, 80), 0xEF, 0xFF, 0xEF, 0xFF, 0xFF, 0xEF, 0xFF, 0xEF,
        .. Enumerable.Range(0, 400).Select(index => (byte)((index * 37) ^ (index >> 3))), .. new byte[40], 0x01, 0x4A, 0x55, 0x7F,

        // Zeros and a sync byte in line.
        .. new byte[40], 0xA5, 0x01, 0x02
    ];

    // 10 PRINT "HELLO"
    private static readonly byte[] s_basic =
    [
        0xD3, 0xD3, 0xD3, (byte)'H', 0xF7, 0x42, 0x0A, 0x00, 0xB2, 0x20, 0x22, .. "HELLO"u8, 0x22, 0x00, 0x00, 0x00
    ];

    private static byte[] Slow() =>
        [.. new byte[255], 0xA5, .. SystemTape.Write("GAME", [(0x7000, s_code)], 0x7000), .. new byte[255], 0xA5, .. s_basic];

    private static byte[] Fast() =>
    [
        .. Enumerable.Repeat((byte)0x55, 256), 0x7F, .. SystemTape.Write("GAME", [(0x7000, s_code)], 0x7000),
        .. Enumerable.Repeat((byte)0x55, 256), 0x7F, .. s_basic
    ];

    private static byte[] Level1() =>
        [.. new byte[128], 0xA5, 0x42, 0x00, 0x42, 0x04, 0x01, 0x02, 0x03, 0x04, 0xB0];

    private static byte[] Tape(string kind) => kind switch
    {
        "slow" => Slow(),
        "fast" => Fast(),
        "both" => [.. Slow(), .. Fast()],
        _ => Level1()
    };

    /// <summary>
    ///  A tape becomes the machine's sound and the sound the same tape, through the faults of real recordings.
    /// </summary>
    /// <param name="kind">The tape's speed.</param>
    /// <param name="stretch">How much longer the recording takes than it should.</param>
    /// <param name="noise">The noise's peak, as a fraction of the signal's.</param>
    /// <param name="inverted">Whether the signal is upside down.</param>
    /// <param name="volume">The signal's peak, as a fraction of the sound's.</param>
    /// <param name="rate">The samples a second.</param>
    [TestMethod]
    [DataRow("slow", 1.0, 0.0, false, 1.0, 44100)]
    [DataRow("slow", 1.1, 0.1, true, 0.2, 22050)]
    [DataRow("slow", 0.9, 0.15, false, 1.0, 48000)]
    [DataRow("fast", 1.0, 0.0, false, 1.0, 44100)]
    [DataRow("fast", 1.1, 0.1, true, 0.2, 48000)]
    [DataRow("fast", 0.9, 0.15, false, 1.0, 22050)]
    [DataRow("level 1", 1.0, 0.0, false, 1.0, 44100)]
    [DataRow("level 1", 1.08, 0.1, true, 0.5, 22050)]
    [DataRow("both", 1.0, 0.05, false, 1.0, 44100)]
    public void ASoundIsTheTape(string kind, double stretch, double noise, bool inverted, double volume, int rate)
    {
        byte[] tape = Tape(kind);
        byte[] wave = Played(Trs80Sound.Write(tape), stretch, noise, inverted, volume, rate);
        (byte[] bytes, int[] frames, _) = Trs80Sound.Read(new(wave));
        bytes.Should().Equal(tape);
        frames.Should().HaveCount(tape.Length + 1).And.BeInAscendingOrder();
    }

    /// <summary>
    ///  A sound's files are listed with when they play and read, and it is changed as the CAS image that it converts to.
    /// </summary>
    /// <param name="kind">The tape's speed.</param>
    /// <param name="seconds">How long the tape's bytes and the silence beside its files take.</param>
    [TestMethod]
    [DataRow("slow", 21.12)]
    [DataRow("fast", 8.62)]
    public void ASoundsFilesRead(string kind, double seconds)
    {
        byte[] tape = Tape(kind);
        MediaReading image = MediaRecognizer.Read(tape, "cas").Single();
        ConvertedImage sound = ImageConverter.Convert(tape, "cas", image, "wav");
        sound.Image.Losses.Should().BeEmpty();
        sound.Image.Notes.Should().BeEmpty();

        MediaReading reading = MediaRecognizer.Read(sound.Image.Bytes, "wav").Single();
        reading.Format.Should().Be("WAV");
        ITapeVolume volume = (ITapeVolume)reading.Volumes.Single();
        volume.FileSystem.Should().Be("TRS-80 tape");
        volume.Problems.Should().BeEmpty();
        volume.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(("GAME", "SYSTEM", null), ("H", "BASIC", null));
        IMediaVolume cas = image.Volumes.Single();
        volume.Read("GAME").Should().Equal(cas.Read("GAME"));
        volume.Read("H").Should().Equal(cas.Read("H"));
        volume.Parts[0].Start.TotalSeconds.Should().BeApproximately(1, 0.01);
        volume.Parts[1].Start.Should().BeGreaterThanOrEqualTo(volume.Parts[0].Start + volume.Parts[0].Length);
        new WaveTape(sound.Image.Bytes).Seconds.Should().BeApproximately(seconds, 0.1);

        FluentActions.Invoking(() => volume.Delete("H")).Should().Throw<InvalidDataException>().WithMessage("*Convert it to CAS*");
        ConvertedImage back = ImageConverter.Convert(sound.Image.Bytes, "wav", reading, "cas");
        back.Image.Bytes.Should().Equal(tape);
        back.Image.Losses.Should().ContainSingle();
    }

    /// <summary>
    ///  A Color Computer's tape becomes its sound, which has the same files, and the sound a tape.
    /// </summary>
    [TestMethod]
    public void AColorComputersTapeConverts()
    {
        byte[] tape = CocoTape.Write("CODE", 0x3000, s_code, 0x3001);
        MediaReading image = MediaRecognizer.Read(tape, "cas").Single();
        ConvertedImage sound = ImageConverter.All(tape, "cas", image).Single();
        sound.Format.Should().Be("WAV");
        sound.Image.Losses.Should().BeEmpty();
        MediaReading reading = MediaRecognizer.Read(sound.Image.Bytes, "wav").Single();
        ConvertedImage back = ImageConverter.All(sound.Image.Bytes, "wav", reading).Single();
        back.Format.Should().Be("CAS");
        IMediaVolume read = MediaRecognizer.Read(back.Image.Bytes, "cas").Single().Volumes.Single();
        read.Read("CODE").Should().Equal(image.Volumes.Single().Read("CODE"));
    }

    /// <summary>
    ///  A recording that loses its sound for a moment has the file with a problem, and the one after it whole.
    /// </summary>
    /// <param name="kind">The tape's speed.</param>
    [TestMethod]
    [DataRow("slow")]
    [DataRow("fast")]
    public void ADropoutIsSaid(string kind)
    {
        byte[] wave = Trs80Sound.Write(Tape(kind));
        Trs80WaveFiles whole = Trs80WaveFiles.OpenWave(wave) ?? throw new AssertFailedException("It has no files.");
        int middle = (int)((whole.Parts[0].Start + (whole.Parts[0].Length * 0.6)).TotalSeconds * Trs80Sound.SampleRate);
        wave.AsSpan(44 + (middle * 2), 1000).Clear();
        Trs80WaveFiles tape = Trs80WaveFiles.OpenWave(wave) ?? throw new AssertFailedException("It has no files.");

        // The zeros and sync byte in what is left of a damaged program can be a leader.
        tape.List()[0].Name.Should().Be("GAME");
        tape.List()[^1].Name.Should().Be("H");
        tape.List().Skip(1).SkipLast(1).Select(file => file.Type).Should().AllBe("data");
        tape.List()[0].Problem.Should().NotBeNull();
        tape.List()[^1].Problem.Should().BeNull();
        tape.Read("H").Should().Equal(whole.Read("H"));
    }

    /// <summary>
    ///  A BASIC program that is cut short takes nothing of the one after it, though the CAS image's bytes would, which its
    ///  conversion says.
    /// </summary>
    /// <param name="isFast">Whether the tape is of 1500 baud.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AProgramCutShortEndsThere(bool isFast)
    {
        // 10 REM and 200 characters.
        byte[] leader = isFast ? [.. Enumerable.Repeat((byte)0x55, 256), 0x7F] : [.. new byte[255], 0xA5];
        byte[] program = [0xD3, 0xD3, 0xD3, (byte)'A', 0xF7, 0x42, 0x0A, 0x00, 0x93, .. Enumerable.Repeat((byte)'X', 200), 0x00, 0x00, 0x00];
        byte[] wave = Trs80Sound.Write([.. leader, .. program, .. leader, .. s_basic]);
        ITapeVolume whole = (ITapeVolume)MediaRecognizer.Read(wave, "wav").Single().Volumes.Single();
        whole.Problems.Should().BeEmpty();
        TapePart part = whole.Parts[0];

        // Before the second of silence after it.
        int end = (int)(((part.Start + part.Length).TotalSeconds - 1) * Trs80Sound.SampleRate);
        int lost = Trs80Sound.SampleRate / 2;
        wave.AsSpan(44 + ((end - lost) * 2), lost * 2).Clear();

        MediaReading reading = MediaRecognizer.Read(wave, "wav").Single();
        ITapeVolume tape = (ITapeVolume)reading.Volumes.Single();
        tape.List().Select(file => file.Name).Should().Equal("A", "H");
        tape.List()[0].Problem.Should().NotBeNull();
        tape.List()[1].Problem.Should().BeNull();
        tape.Read("H").Should().Equal(whole.Read("H"));
        ImageConverter.Convert(wave, "wav", reading, "cas").Image.Losses.Should().Contain(loss => loss.StartsWith("'A' does not read"));
    }

    /// <summary>
    ///  A recording that starts straight after one of another speed ends it, and both read.
    /// </summary>
    /// <param name="isFastFirst">Whether the first one is of 1500 baud.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnotherSpeedEndsARecording(bool isFastFirst)
    {
        byte[] slow = Trs80Sound.Write([.. new byte[255], 0xA5, .. s_basic]);
        byte[] fast = Trs80Sound.Write(Fast());
        (byte[] first, byte[] second) = isFastFirst ? (fast, slow) : (slow, fast);

        // Each has a second of silence at each end, of which a twentieth is left between them.
        int cut = Trs80Sound.SampleRate * 2 * 95 / 100 / 2 * 2;
        byte[] joined = [.. first.AsSpan(44, first.Length - 44 - (Trs80Sound.SampleRate * 2)), .. second.AsSpan(44 + cut)];
        byte[] wave = WaveFile.Create(joined.Length / 2, Trs80Sound.SampleRate);
        joined.CopyTo(wave, 44);
        ITapeVolume tape = (ITapeVolume)MediaRecognizer.Read(wave, "wav").Single().Volumes.Single();
        string[] types = isFastFirst ? ["SYSTEM", "BASIC", "BASIC"] : ["BASIC", "SYSTEM", "BASIC"];
        tape.List().Select(file => file.Type).Should().Equal(types);
        tape.List().Select(file => file.Problem).Should().OnlyContain(problem => string.IsNullOrEmpty(problem));
    }

    /// <summary>
    ///  A damaged block on a Level I tape is written at that tape's speed.
    /// </summary>
    [TestMethod]
    public void ADamagedLevel1BlockKeepsItsSpeed()
    {
        byte[] damaged = Level1();
        damaged[^1]++;
        double whole = new WaveTape(Trs80Sound.Write([.. Level1(), .. Level1()])).Seconds;
        new WaveTape(Trs80Sound.Write([.. Level1(), .. damaged])).Seconds.Should().BeApproximately(whole, 0.01);
    }

    /// <summary>
    ///  A file that is damaged in the image is not said to be lost in its sound, and too long a tape is not written.
    /// </summary>
    [TestMethod]
    public void OnlyWhatTheSoundLosesIsSaid()
    {
        // With a shorter leader than one that is read from a sound has.
        byte[] tape = [.. new byte[16], 0xA5, .. SystemTape.Write("GAME", [(0x7000, s_code)], 0x7000)[..300]];
        ConvertedImage sound = ImageConverter.All(tape, "cas", MediaRecognizer.Read(tape, "cas").Single()).Single();
        sound.Image.Losses.Should().BeEmpty();
        sound.Image.Notes.Should().ContainSingle();

        byte[] tooLong = [.. new byte[255], 0xA5, .. s_basic, .. new byte[0x40000]];
        MediaReading reading = MediaRecognizer.Read(tooLong, "cas").Single();
        ImageConverter.All(tooLong, "cas", reading).Should().BeEmpty();
        FluentActions.Invoking(() => ImageConverter.Convert(tooLong, "cas", reading, "wav")).Should().Throw<InvalidDataException>().WithMessage("*45 minutes*");
    }

    /// <summary>
    ///  Runs a machine while its motor does, and gives what it writes to the tape as a sound.
    /// </summary>
    /// <param name="cassette">The machine's interface, whose motor runs.</param>
    /// <param name="run">Runs the machine for so many cycles.</param>
    /// <param name="hertz">The cycles a second.</param>
    /// <returns>The sound, a second of silence, what the machine writes, and another second.</returns>
    internal static byte[] Written(Trs80Cassette cassette, Action<ulong> run, int hertz)
    {
        const int Rate = Trs80Sound.SampleRate;
        List<short> samples = [.. new short[Rate]];
        long cycles = 0;
        while (cassette.MotorOn)
        {
            short level = cassette.OutputLevel switch
            {
                1 => 15_000,
                2 => -15_000,
                _ => 0
            };

            const int Step = 8;
            run(Step);
            cycles += Step;
            cycles.Should().BeLessThan(60L * hertz);
            while (samples.Count - Rate < cycles * Rate / hertz) { samples.Add(level); }
        }

        byte[] wave = WaveFile.Create(samples.Count + Rate, Rate);
        for (int index = 0; index < samples.Count; index++)
        {
            WaveFile.Put(wave, index, samples[index]);
        }

        return wave;
    }

    /// <summary>
    ///  Checks that a machine's sound is read as the bytes that its interface recorded, and that those bytes' own sound
    ///  has the machine's times.
    /// </summary>
    /// <param name="wave">The machine's sound.</param>
    /// <param name="recorded">The bytes.</param>
    internal static void Check(byte[] wave, IReadOnlyList<byte> recorded)
    {
        byte[] bytes = Trs80Sound.Read(new(wave)).Bytes;
        bytes.Should().Equal(recorded.Take(bytes.Length));
        (recorded.Count - bytes.Length).Should().BeLessThanOrEqualTo(1);
        byte[] made = Trs80Sound.Write(bytes);
        double machine = Length(wave);
        Length(made).Should().BeApproximately(machine, machine * 0.12);

        static double Length(byte[] wave)
        {
            int[] frames = Trs80Sound.Read(new(wave)).Frames;
            return (double)frames[^1] - frames[0];
        }
    }

    // A sound as a recorder plays it: through what passes no steady level, at another speed, with noise.
    private static byte[] Played(byte[] wave, double stretch, double noise, bool inverted, double volume, int rate)
    {
        WaveFile file = WaveFile.Read(wave);
        int count = (int)(file.Frames * stretch * rate / file.SampleRate);
        byte[] played = WaveFile.Create(count, rate);
        Random random = new(1);
        double low = 0;
        double steady = 0;
        for (int frame = 0; frame < count; frame++)
        {
            double sample = file.Sample((int)Math.Min(frame / stretch / rate * file.SampleRate, file.Frames - 1));
            low += (sample - low) * Math.Min(1, 2 * Math.PI * 6000 / rate);
            steady += (low - steady) * 2 * Math.PI * 100 / rate;
            double value = ((low - steady) * (inverted ? -1 : 1)) + (((random.NextDouble() * 2) - 1) * noise * 20_000);
            WaveFile.Put(played, frame, (short)Math.Clamp(value * volume, short.MinValue, short.MaxValue));
        }

        return played;
    }
}
