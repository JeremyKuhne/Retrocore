// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media;

/// <summary>
///  A WAV file's samples, read in place: PCM of 8, 16, 24 or 32 bits, or 32-bit float, in any number of channels,
///  as the machines that read tapes from recordings take them.
/// </summary>
/// <remarks>
///  <para>
///   A WAV file is a RIFF file of type <c>WAVE</c>: a <c>fmt </c> chunk gives the format, the sample rate, the
///   channels and the bits a sample, and a <c>data</c> chunk holds the frames, each a sample of every channel in turn,
///   little-endian. 8-bit samples are unsigned around 128, wider ones signed. <c>WAVE_FORMAT_EXTENSIBLE</c> (0xFFFE)
///   names its format in the first two bytes of its subformat GUID. Other chunks, such as <c>LIST</c>, are passed
///   over; of more than one <c>data</c> chunk, the last holds the samples.
///  </para>
///  <para>
///   <see cref="Sample"/> gives every sample on one scale, that of a signed 16-bit sample, so a tape reader's
///   thresholds hold for every width. <see cref="Create"/> and <see cref="Put"/> write the 16-bit mono files the
///   machines save.
///  </para>
/// </remarks>
public readonly ref struct WaveFile
{
    /// <summary>
    ///  The length of the header <see cref="Create"/> writes before the samples.
    /// </summary>
    public const int HeaderLength = 44;

    private const ushort Pcm = 1;
    private const ushort Float = 3;
    private const ushort Extensible = 0xFFFE;

    private readonly ReadOnlySpan<byte> _data;
    private readonly int _frame;
    private readonly int _width;

    private WaveFile(ReadOnlySpan<byte> data, int rate, int channels, int bits, bool isFloat, bool hasData, string? truncation)
    {
        _data = data;
        SampleRate = rate;
        Channels = channels;
        BitsPerSample = bits;
        IsFloat = isFloat;
        HasData = hasData;
        Truncation = truncation;
        _width = bits / 8;
        _frame = channels * _width;
        Frames = data.Length / _frame;
    }

    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    public int SampleRate { get; }

    /// <summary>
    ///  Gets the channels in each frame.
    /// </summary>
    public int Channels { get; }

    /// <summary>
    ///  Gets the bits in each sample.
    /// </summary>
    public int BitsPerSample { get; }

    /// <summary>
    ///  Gets whether the samples are IEEE floats rather than integers.
    /// </summary>
    public bool IsFloat { get; }

    /// <summary>
    ///  Gets the frames: the samples of each channel.
    /// </summary>
    public int Frames { get; }

    /// <summary>
    ///  Gets whether the file has a <c>data</c> chunk, which a file cut short before its samples lacks.
    /// </summary>
    public bool HasData { get; }

    /// <summary>
    ///  Gets why the file is cut short, a <c>fmt </c> or <c>data</c> chunk declaring more bytes than follow it, or
    ///  null. The samples are those that are there.
    /// </summary>
    public string? Truncation { get; }

    /// <summary>
    ///  Gets whether bytes start as a WAV file does.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they start <c>RIFF</c>, then <c>WAVE</c>.</returns>
    public static bool IsWave(ReadOnlySpan<byte> image) =>
        image.Length >= 12 && image[..4].SequenceEqual("RIFF"u8) && image.Slice(8, 4).SequenceEqual("WAVE"u8);

    /// <summary>
    ///  Reads a WAV file's format and finds its samples, which stay in <paramref name="wave"/>.
    /// </summary>
    /// <param name="wave">The file's bytes.</param>
    /// <returns>The file.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is not a WAV file, or its samples are not PCM of 8, 16, 24 or 32 bits or 32-bit float.
    /// </exception>
    public static WaveFile Read(ReadOnlySpan<byte> wave)
    {
        if (!IsWave(wave)) { throw new InvalidDataException("The file is not a WAV file."); }

        int channels = 0;
        int rate = 0;
        int bits = 0;
        ushort format = 0;
        ReadOnlySpan<byte> samples = default;
        bool found = false;
        string? truncation = null;
        int offset = 12;
        while (offset + 8 <= wave.Length)
        {
            ReadOnlySpan<byte> id = wave.Slice(offset, 4);
            uint declared = BinaryPrimitives.ReadUInt32LittleEndian(wave[(offset + 4)..]);
            int available = wave.Length - offset - 8;
            bool needed = id.SequenceEqual("fmt "u8) || id.SequenceEqual("data"u8);
            if (needed && declared > (uint)available)
            {
                truncation ??= $"The WAV file's {System.Text.Encoding.ASCII.GetString(id).Trim()} chunk says {declared} bytes, but only {available} follow.";
            }

            int size = (int)Math.Min(declared, (uint)available);
            ReadOnlySpan<byte> body = wave.Slice(offset + 8, size);
            if (id.SequenceEqual("fmt "u8) && size >= 16)
            {
                format = BinaryPrimitives.ReadUInt16LittleEndian(body);
                if (format == Extensible && size >= 26)
                {
                    format = BinaryPrimitives.ReadUInt16LittleEndian(body[24..]);
                }

                if (format is not (Pcm or Float))
                {
                    throw new InvalidDataException("Only PCM and float WAV files are supported.");
                }

                channels = BinaryPrimitives.ReadUInt16LittleEndian(body[2..]);
                rate = BinaryPrimitives.ReadInt32LittleEndian(body[4..]);
                bits = BinaryPrimitives.ReadUInt16LittleEndian(body[14..]);
            }
            else if (id.SequenceEqual("data"u8))
            {
                samples = body;
                found = true;
            }

            offset += 8 + size + (size & 1);
        }

        bool isFloat = format == Float;
        if (channels < 1 || rate <= 0 || (isFloat ? bits != 32 : bits is not (8 or 16 or 24 or 32)))
        {
            throw new InvalidDataException("The WAV file must be 8, 16, 24 or 32-bit PCM, or 32-bit float.");
        }

        return new(samples, rate, channels, bits, isFloat, found, truncation);
    }

    /// <summary>
    ///  Gets a sample on the scale of a signed 16-bit sample, -32768 to 32767.
    /// </summary>
    /// <param name="frame">The frame, from 0 to <see cref="Frames"/> - 1.</param>
    /// <param name="channel">The channel, from 0 to <see cref="Channels"/> - 1.</param>
    /// <returns>The sample.</returns>
    public int Sample(int frame, int channel = 0)
    {
        ReadOnlySpan<byte> at = _data[((frame * _frame) + (channel * _width))..];
        if (IsFloat)
        {
            float value = BinaryPrimitives.ReadSingleLittleEndian(at);
            return float.IsNaN(value) ? 0 : (int)Math.Clamp(value * 32768f, short.MinValue, short.MaxValue);
        }

        // The most significant 16 bits of a wider sample, which hold all a tape's signal.
        return _width switch
        {
            1 => (at[0] - 128) << 8,
            2 => BinaryPrimitives.ReadInt16LittleEndian(at),
            3 => (short)(at[1] | (at[2] << 8)),
            _ => BinaryPrimitives.ReadInt16LittleEndian(at[2..]),
        };
    }

    /// <summary>
    ///  Gets the channel that carries the most signal, by how much its samples move from one to the next, so a
    ///  constant level, as of a silent channel with a DC offset, counts for nothing.
    /// </summary>
    /// <returns>The channel, 0 for a mono file or one with no samples.</returns>
    public int LoudestChannel()
    {
        if (Channels == 1 || Frames < 2) { return 0; }
        int loudest = 0;
        long most = -1;
        for (int channel = 0; channel < Channels; channel++)
        {
            long moves = 0;
            int last = Sample(0, channel);
            for (int frame = 1; frame < Frames; frame++)
            {
                int value = Sample(frame, channel);
                moves += Math.Abs(value - last);
                last = value;
            }

            if (moves > most)
            {
                most = moves;
                loudest = channel;
            }
        }

        return loudest;
    }

    /// <summary>
    ///  Gives the bytes of the frames, without any after the last whole one.
    /// </summary>
    /// <returns>The bytes.</returns>
    internal byte[] FrameBytes() => _data[..(Frames * _frame)].ToArray();

    /// <summary>
    ///  Gets the bytes in a frame.
    /// </summary>
    internal int FrameLength => _frame;

    /// <summary>
    ///  Writes a sample in this file's format, the same in every channel.
    /// </summary>
    /// <param name="frame">Where the frame's bytes go.</param>
    /// <param name="value">The sample, on the scale of a signed 16-bit one.</param>
    internal void PutFrame(Span<byte> frame, short value)
    {
        for (int channel = 0; channel < Channels; channel++)
        {
            Span<byte> at = frame[(channel * _width)..];
            if (IsFloat)
            {
                BinaryPrimitives.WriteSingleLittleEndian(at, value / 32768f);
                continue;
            }

            if (_width == 1)
            {
                at[0] = (byte)((value >> 8) + 128);
                continue;
            }

            // The most significant 16 bits of a wider sample.
            at[..(_width - 2)].Clear();
            BinaryPrimitives.WriteInt16LittleEndian(at[(_width - 2)..], value);
        }
    }

    /// <summary>
    ///  Gives a WAV file with other samples, and its other chunks as they are, but for the count of samples in one.
    /// </summary>
    /// <param name="wave">The file.</param>
    /// <param name="samples">The bytes of the samples, in the file's format.</param>
    /// <returns>The new file.</returns>
    /// <exception cref="InvalidDataException">The file has no samples, or the new one is too large.</exception>
    internal static byte[] Replace(ReadOnlySpan<byte> wave, ReadOnlySpan<byte> samples)
    {
        // The last of more than one has the samples.
        int found = -1;
        int after = 0;
        int fact = -1;
        int frame = 1;
        for (int offset = 12; offset + 8 <= wave.Length;)
        {
            uint declared = BinaryPrimitives.ReadUInt32LittleEndian(wave[(offset + 4)..]);
            int size = (int)Math.Min(declared, (uint)(wave.Length - offset - 8));
            int next = Math.Min(offset + 8 + size + (size & 1), wave.Length);
            if (wave.Slice(offset, 4).SequenceEqual("data"u8))
            {
                (found, after) = (offset, next);
            }

            // A file of floats has how many samples each channel has.
            if (wave.Slice(offset, 4).SequenceEqual("fact"u8) && size >= 4) { fact = offset + 8; }
            if (wave.Slice(offset, 4).SequenceEqual("fmt "u8) && size >= 16)
            {
                frame = Math.Max(1, BinaryPrimitives.ReadUInt16LittleEndian(wave[(offset + 10)..]) * BinaryPrimitives.ReadUInt16LittleEndian(wave[(offset + 22)..]) / 8);
            }

            offset = next;
        }

        if (found < 0) { throw new InvalidDataException("The WAV file has no samples."); }
        long length = found + 8L + samples.Length + (samples.Length & 1) + wave.Length - after;
        if (length > Array.MaxLength)
        {
            throw new InvalidDataException("The recording would be larger than a WAV file here can be.");
        }

        byte[] changed = new byte[length];
        wave[..found].CopyTo(changed);
        BinaryPrimitives.WriteInt32LittleEndian(changed.AsSpan(4), changed.Length - 8);
        "data"u8.CopyTo(changed.AsSpan(found));
        BinaryPrimitives.WriteInt32LittleEndian(changed.AsSpan(found + 4), samples.Length);
        samples.CopyTo(changed.AsSpan(found + 8));
        wave[after..].CopyTo(changed.AsSpan(changed.Length - (wave.Length - after)));
        if (fact >= 0)
        {
            BinaryPrimitives.WriteInt32LittleEndian(changed.AsSpan(fact < found ? fact : fact + changed.Length - wave.Length), samples.Length / frame);
        }

        return changed;
    }

    /// <summary>
    ///  Makes a 16-bit mono WAV file of silence, its header written, for <see cref="Put"/> to fill.
    /// </summary>
    /// <param name="samples">The samples.</param>
    /// <param name="rate">The samples a second.</param>
    /// <returns>The file's bytes.</returns>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The rate is not positive or too high, or the samples are negative or too many.
    /// </exception>
    public static byte[] Create(long samples, int rate)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(rate);
        ArgumentOutOfRangeException.ThrowIfNegative(samples);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(rate, int.MaxValue / 2);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(samples, (Array.MaxLength - HeaderLength) / 2);
        byte[] wave = new byte[HeaderLength + (samples * 2)];
        Span<byte> span = wave;
        "RIFF"u8.CopyTo(span);
        BinaryPrimitives.WriteInt32LittleEndian(span[4..], wave.Length - 8);
        "WAVEfmt "u8.CopyTo(span[8..]);
        BinaryPrimitives.WriteInt32LittleEndian(span[16..], 16);
        BinaryPrimitives.WriteUInt16LittleEndian(span[20..], Pcm);
        BinaryPrimitives.WriteInt16LittleEndian(span[22..], 1);
        BinaryPrimitives.WriteInt32LittleEndian(span[24..], rate);
        BinaryPrimitives.WriteInt32LittleEndian(span[28..], rate * 2);
        BinaryPrimitives.WriteInt16LittleEndian(span[32..], 2);
        BinaryPrimitives.WriteInt16LittleEndian(span[34..], 16);
        "data"u8.CopyTo(span[36..]);
        BinaryPrimitives.WriteInt32LittleEndian(span[40..], (int)(samples * 2));
        return wave;
    }

    /// <summary>
    ///  Writes a sample of a file <see cref="Create"/> made.
    /// </summary>
    /// <param name="wave">The file.</param>
    /// <param name="sample">The sample's index.</param>
    /// <param name="value">The sample.</param>
    public static void Put(Span<byte> wave, long sample, short value) =>
        BinaryPrimitives.WriteInt16LittleEndian(wave[(int)(HeaderLength + (sample * 2))..], value);
}
