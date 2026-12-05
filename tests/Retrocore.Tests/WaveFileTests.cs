// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Commodore;
using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  The WAV files the tape readers share: every sample width and float on one scale, any number of channels, the
///  channel with the signal, files cut short, and the 16-bit mono files the machines write.
/// </summary>
[TestClass]
public class WaveFileTests
{
    private static readonly short[] s_samples = [0, 16384, 32767, -16384, -32768, 256, -256];

    /// <summary>
    ///  Every width, and float, reads on the scale of a 16-bit sample, from any channel of a frame.
    /// </summary>
    /// <param name="bits">The bits a sample.</param>
    /// <param name="isFloat">Whether the samples are floats.</param>
    /// <param name="channels">The channels.</param>
    /// <param name="extensible">Whether the format is WAVE_FORMAT_EXTENSIBLE.</param>
    [TestMethod]
    [DataRow(8, false, 1, false)]
    [DataRow(16, false, 1, false)]
    [DataRow(16, false, 2, false)]
    [DataRow(24, false, 2, false)]
    [DataRow(32, false, 1, false)]
    [DataRow(32, true, 2, false)]
    [DataRow(16, false, 2, true)]
    [DataRow(32, true, 1, true)]
    public void EveryFormatReadsOnOneScale(int bits, bool isFloat, int channels, bool extensible)
    {
        byte[] wave = Make(bits, isFloat, channels, extensible, 22050, s_samples);
        WaveFile file = WaveFile.Read(wave);
        file.SampleRate.Should().Be(22050);
        file.Channels.Should().Be(channels);
        file.BitsPerSample.Should().Be(bits);
        file.IsFloat.Should().Be(isFloat);
        file.Frames.Should().Be(s_samples.Length);
        file.HasData.Should().BeTrue();
        file.Truncation.Should().BeNull();
        for (int frame = 0; frame < s_samples.Length; frame++)
        {
            // 8 bits keep only the top byte of a 16-bit sample.
            int expected = bits == 8 ? s_samples[frame] & ~0xFF : s_samples[frame];
            for (int channel = 0; channel < channels; channel++)
            {
                // The second channel carries the same signal inverted, so a channel mix-up shows.
                int want = channel == 0 ? expected : Inverted(expected, bits);
                file.Sample(frame, channel).Should().BeCloseTo(want, 1, "frame {0}, channel {1}", frame, channel);
            }
        }
    }

    /// <summary>
    ///  Files that are not PCM or float WAV, or have a width no tape reader takes, are refused.
    /// </summary>
    [TestMethod]
    public void OtherFilesAreRefused()
    {
        ((Action)(() => WaveFile.Read("RIFF....AVI "u8))).Should().Throw<InvalidDataException>().WithMessage("*not a WAV*");

        byte[] adpcm = Make(16, isFloat: false, 1, extensible: false, 8000, s_samples);
        BinaryPrimitives.WriteUInt16LittleEndian(adpcm.AsSpan(20), 2);
        ((Action)(() => WaveFile.Read(adpcm))).Should().Throw<InvalidDataException>().WithMessage("*PCM and float*");

        byte[] twelve = Make(16, isFloat: false, 1, extensible: false, 8000, s_samples);
        BinaryPrimitives.WriteUInt16LittleEndian(twelve.AsSpan(34), 12);
        ((Action)(() => WaveFile.Read(twelve))).Should().Throw<InvalidDataException>().WithMessage("*8, 16, 24 or 32*");

        byte[] float16 = Make(32, isFloat: true, 1, extensible: false, 8000, s_samples);
        BinaryPrimitives.WriteUInt16LittleEndian(float16.AsSpan(34), 16);
        ((Action)(() => WaveFile.Read(float16))).Should().Throw<InvalidDataException>().WithMessage("*32-bit float*");
    }

    /// <summary>
    ///  A file cut short in its samples reads the samples that are there and says why; one cut before them has none.
    /// </summary>
    [TestMethod]
    public void CutShortFilesSaySo()
    {
        byte[] wave = Make(16, isFloat: false, 1, extensible: false, 8000, s_samples);
        WaveFile cut = WaveFile.Read(wave.AsSpan(0, wave.Length - 4));
        cut.Truncation.Should().Contain("data chunk says 14 bytes, but only 10 follow");
        cut.Frames.Should().Be(5);
        cut.Sample(4).Should().Be(s_samples[4]);

        WaveFile header = WaveFile.Read(wave.AsSpan(0, 36));
        header.HasData.Should().BeFalse();
        header.Frames.Should().Be(0);
    }

    /// <summary>
    ///  The loudest channel is the one that moves most, so a silent channel held off its middle loses to the signal,
    ///  and other chunks before the samples are passed over.
    /// </summary>
    [TestMethod]
    public void TheLoudestChannelCarriesTheSignal()
    {
        const int Frames = 400;
        short[] left = new short[Frames];
        short[] right = new short[Frames];
        for (int i = 0; i < Frames; i++)
        {
            left[i] = 20000;
            right[i] = (short)(Math.Sin(i * 0.3) * 3000);
        }

        byte[] wave = Stereo(left, right);
        WaveFile file = WaveFile.Read(wave);
        file.LoudestChannel().Should().Be(1);
        new WaveTape(wave).Channel.Should().Be(1);
        WaveFile.Read(Stereo(right, left)).LoudestChannel().Should().Be(0);
    }

    /// <summary>
    ///  The files the machines write read back sample for sample.
    /// </summary>
    [TestMethod]
    public void CreatedFilesReadBack()
    {
        byte[] wave = WaveFile.Create(s_samples.Length, 44100);
        for (int i = 0; i < s_samples.Length; i++) { WaveFile.Put(wave, i, s_samples[i]); }

        WaveFile file = WaveFile.Read(wave);
        file.SampleRate.Should().Be(44100);
        file.Channels.Should().Be(1);
        Enumerable.Range(0, file.Frames).Select(i => WaveFile.Read(wave).Sample(i)).Should().Equal(s_samples.Select(s => (int)s));
        WaveFile.Create(0, 8000).Should().HaveCount(WaveFile.HeaderLength);
        ((Action)(() => WaveFile.Create(1, 0))).Should().Throw<ArgumentOutOfRangeException>();
        ((Action)(() => WaveFile.Create(1, (int.MaxValue / 2) + 1))).Should().Throw<ArgumentOutOfRangeException>();
        ((Action)(() => WaveFile.Create(((Array.MaxLength - WaveFile.HeaderLength) / 2) + 1, 8000))).Should().Throw<ArgumentOutOfRangeException>();
        ((Action)(() => WaveFile.Create(-1, 8000))).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Of two <c>data</c> chunks the last holds the samples, as the tape readers always took them.
    /// </summary>
    [TestMethod]
    public void TheLastDataChunkHoldsTheSamples()
    {
        byte[] first = Make(16, isFloat: false, 1, extensible: false, 8000, [1000, 2000]);
        byte[] second = Make(16, isFloat: false, 1, extensible: false, 8000, [3000, 4000, 5000]);
        byte[] wave = [.. first, .. second.AsSpan(36)];
        BinaryPrimitives.WriteInt32LittleEndian(wave.AsSpan(4), wave.Length - 8);
        WaveFile file = WaveFile.Read(wave);
        file.Frames.Should().Be(3);
        file.Sample(0).Should().Be(3000);
        file.Sample(2).Should().Be(5000);
    }

    /// <summary>
    ///  A recording is a tape that never changes: its snapshot is its file, which its codec writes back unchanged,
    ///  and its lock changes its version.
    /// </summary>
    [TestMethod]
    public void AWaveTapeIsItsFile()
    {
        byte[] wave = Make(24, isFloat: false, 2, extensible: false, 48000, s_samples);
        WaveTape tape = new(wave);
        tape.SampleRate.Should().Be(48000);
        tape.Frames.Should().Be(s_samples.Length);
        tape.IsDirty.Should().BeFalse();
        tape.IsWriteProtected.Should().BeTrue("a recording only plays");
        MediumSnapshot snapshot = tape.Snapshot();
        snapshot.Kind.Should().Be(WaveTape.SnapshotKind);
        new WaveTapeCodec().Encode(snapshot).Bytes.Should().Equal(wave);
        new WaveTapeCodec().Format.Should().Be("WAV");

        long version = tape.Version;
        tape.IsWriteProtected = false;
        tape.Version.Should().Be(version + 1);
        ((Action)(() => new WaveTapeCodec().Encode(new MediumSnapshot("cas", 0, WriteProtected: false, wave)))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new WaveTape("not a wave"u8))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  The machines that read recordings take every width through the shared reader: a Commodore tape from a
    ///  24-bit stereo file reads as from the 16-bit mono file it was made from.
    /// </summary>
    [TestMethod]
    public void TapeReadersTakeEveryWidth()
    {
        int[] pulses = [1000, 2000, 3000, 1500];
        byte[] mono = CommodoreWave.Write(pulses, rate: 100_000);
        WaveFile source = WaveFile.Read(mono);
        short[] samples = [.. Enumerable.Range(0, source.Frames).Select(i => (short)WaveFile.Read(mono).Sample(i))];
        byte[] wide = Make(24, isFloat: false, 2, extensible: false, 100_000, samples);
        CommodoreWave.Read(wide).Pulses.Should().Equal(CommodoreWave.Read(mono).Pulses);
        CommodoreWave.Read(mono).Pulses.Should().Equal(pulses);
    }

    // The sample the second channel carries: the first inverted, at the width's precision.
    private static int Inverted(int sample, int bits) => bits == 8
        ? Math.Clamp(-sample, -32768, 32767) & ~0xFF
        : Math.Clamp(-sample, -32768, 32767);

    // A WAV file of samples in a format, the second and later channels carrying them inverted.
    private static byte[] Make(int bits, bool isFloat, int channels, bool extensible, int rate, short[] samples)
    {
        int width = bits / 8;
        int fmt = extensible ? 40 : 16;
        int data = samples.Length * channels * width;
        byte[] wave = new byte[12 + 8 + fmt + 8 + data];
        Span<byte> span = wave;
        "RIFF"u8.CopyTo(span);
        BinaryPrimitives.WriteInt32LittleEndian(span[4..], wave.Length - 8);
        "WAVEfmt "u8.CopyTo(span[8..]);
        BinaryPrimitives.WriteInt32LittleEndian(span[16..], fmt);
        ushort format = (ushort)(isFloat ? 3 : 1);
        BinaryPrimitives.WriteUInt16LittleEndian(span[20..], extensible ? (ushort)0xFFFE : format);
        BinaryPrimitives.WriteUInt16LittleEndian(span[22..], (ushort)channels);
        BinaryPrimitives.WriteInt32LittleEndian(span[24..], rate);
        BinaryPrimitives.WriteInt32LittleEndian(span[28..], rate * channels * width);
        BinaryPrimitives.WriteUInt16LittleEndian(span[32..], (ushort)(channels * width));
        BinaryPrimitives.WriteUInt16LittleEndian(span[34..], (ushort)bits);
        if (extensible)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(span[36..], 22);
            BinaryPrimitives.WriteUInt16LittleEndian(span[38..], (ushort)bits);
            BinaryPrimitives.WriteUInt16LittleEndian(span[44..], format);
            Convert.FromHexString("000000001000800000AA00389B71").CopyTo(span[46..]);
        }

        int at = 20 + fmt;
        "data"u8.CopyTo(span[at..]);
        BinaryPrimitives.WriteInt32LittleEndian(span[(at + 4)..], data);
        at += 8;
        foreach (short sample in samples)
        {
            for (int channel = 0; channel < channels; channel++)
            {
                int value = channel == 0 ? sample : Math.Clamp(-sample, short.MinValue, short.MaxValue);
                Write(span[at..], value, bits, isFloat);
                at += width;
            }
        }

        return wave;
    }

    private static void Write(Span<byte> at, int value, int bits, bool isFloat)
    {
        if (isFloat)
        {
            BinaryPrimitives.WriteSingleLittleEndian(at, value / 32768f);
            return;
        }

        switch (bits)
        {
            case 8:
                at[0] = (byte)((value >> 8) + 128);
                break;
            case 16:
                BinaryPrimitives.WriteInt16LittleEndian(at, (short)value);
                break;
            case 24:
                at[0] = 0x5A;
                BinaryPrimitives.WriteInt16LittleEndian(at[1..], (short)value);
                break;
            default:
                BinaryPrimitives.WriteInt32LittleEndian(at, (value << 16) | 0x5A5A);
                break;
        }
    }

    // A 16-bit stereo file, with a LIST chunk before its samples.
    private static byte[] Stereo(short[] left, short[] right)
    {
        byte[] list = [.. "LIST"u8, 4, 0, 0, 0, .. "INFO"u8];
        byte[] plain = Make(16, isFloat: false, 2, extensible: false, 8000, left);
        for (int i = 0; i < right.Length; i++)
        {
            BinaryPrimitives.WriteInt16LittleEndian(plain.AsSpan(44 + (i * 4) + 2), right[i]);
        }

        byte[] wave = [.. plain.AsSpan(0, 36), .. list, .. plain.AsSpan(36)];
        BinaryPrimitives.WriteInt32LittleEndian(wave.AsSpan(4), wave.Length - 8);
        return wave;
    }
}
