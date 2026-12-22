// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Atari;

/// <summary>
///  An Atari cassette as the 410 recorder's data line sees it: records of bytes, each after a gap of steady mark tone,
///  at a baud rate, and runs of raw tone for what isn't bytes, as <c>.cas</c> files hold them.
/// </summary>
/// <remarks>
///  <para>
///   A <c>.cas</c> file is chunks of a four-character type, a 16-bit length and a 16-bit auxiliary value, all little
///   endian, then the data. <c>FUJI</c> holds a description; <c>baud</c> sets the rate for the records after it (aux);
///   <c>data</c> is a record, aux the gap before it in milliseconds; <c>fsk </c> is raw tone, aux the gap before it and
///   the data 16-bit durations in tenths of a millisecond of alternating space and mark, space first. The 410
///   decodes the tones, mark (5,327 Hz) to a 1 and space (3,995 Hz) to a 0, and each byte is a 0 start bit, the
///   eight bits low first, and a 1 stop bit.
///  </para>
///  <para>
///   <c>pwms</c>, <c>pwmc</c>, <c>pwmd</c> and <c>pwml</c> hold the pulses of tapes for turbo recorders
///   (<see cref="AtariTurboSignal"/>), which other recorders can't read.
///  </para>
/// </remarks>
public sealed class AtariTape : IMedium
{
    /// <summary>
    ///  The snapshot kind: the tape as a <c>.cas</c> file.
    /// </summary>
    public const string SnapshotKind = "atari-tape";

    /// <summary>
    ///  The standard baud rate, 600.
    /// </summary>
    public const int StandardBaud = 600;

    private readonly List<AtariTapeBlock> _blocks;
    private bool _writeProtected;

    /// <summary>
    ///  Constructs a tape.
    /// </summary>
    /// <param name="blocks">The blocks, in order.</param>
    /// <param name="description">The <c>FUJI</c> description.</param>
    public AtariTape(IEnumerable<AtariTapeBlock>? blocks = null, string description = "")
    {
        _blocks = [.. blocks ?? []];
        Description = description;
    }

    /// <summary>
    ///  Gets the blocks.
    /// </summary>
    public IReadOnlyList<AtariTapeBlock> Blocks => _blocks;

    /// <summary>
    ///  Gets or sets the description in the <c>FUJI</c> chunk.
    /// </summary>
    public string Description { get; set; }

    /// <summary>
    ///  Gets the sound track of a tape read from a stereo recording, or null. It isn't in a snapshot or a file saved.
    /// </summary>
    public AtariTapeSound? Sound { get; internal set; }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <summary>
    ///  Gets whether recording has changed the tape since it was loaded or last saved.
    /// </summary>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
        }
    }

    /// <summary>
    ///  Gets the tape's length in seconds.
    /// </summary>
    public double Duration => _blocks.Sum(block => block.Duration);

    /// <summary>
    ///  Reads a <c>.cas</c> file.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file isn't a <c>.cas</c>.</exception>
    public static AtariTape Load(ReadOnlySpan<byte> image)
    {
        if (image.Length < 8 || !image[..4].SequenceEqual("FUJI"u8))
        {
            throw new InvalidDataException("A .cas file starts with a FUJI chunk.");
        }

        List<AtariTapeBlock> blocks = [];
        string? description = null;
        int baud = StandardBaud;
        AtariTurboSettings? turbo = null;
        int offset = 0;
        while (offset + 8 <= image.Length)
        {
            ReadOnlySpan<byte> type = image.Slice(offset, 4);
            int length = BinaryPrimitives.ReadUInt16LittleEndian(image[(offset + 4)..]);
            int aux = BinaryPrimitives.ReadUInt16LittleEndian(image[(offset + 6)..]);
            offset += 8;
            if (offset + length > image.Length) { throw new InvalidDataException("A .cas chunk runs past the end."); }
            ReadOnlySpan<byte> data = image.Slice(offset, length);
            offset += length;
            if (type.SequenceEqual("FUJI"u8))
            {
                // Later ones label parts of the tape.
                description ??= Encoding.Latin1.GetString(data);
            }
            else if (type.SequenceEqual("baud"u8))
            {
                if (aux != 0) { baud = aux; }
            }
            else if (type.SequenceEqual("data"u8))
            {
                blocks.Add(new(Gap(blocks, aux, turbo: false), baud, data.ToArray(), Durations: null));
            }
            else if (type.SequenceEqual("fsk "u8))
            {
                ushort[] durations = new ushort[length / 2];
                for (int i = 0; i < durations.Length; i++)
                {
                    durations[i] = BinaryPrimitives.ReadUInt16LittleEndian(data[(i * 2)..]);
                }

                blocks.Add(new(Gap(blocks, aux, turbo: false), baud, [], durations));
            }
            else if (type.SequenceEqual("pwms"u8))
            {
                int rate = length < 2 ? 0 : BinaryPrimitives.ReadUInt16LittleEndian(data);
                if (rate == 0) { throw new InvalidDataException("A .cas file's pwms chunk gives no rate."); }

                // The pulse's type is the low two bits: 1 falls first, 2 rises first.
                turbo = new(rate, FallsFirst: (aux & 3) != 2, HighBitFirst: (aux & 4) != 0);
            }
            else if (type[..3].SequenceEqual("pwm"u8))
            {
                if (turbo is not { } settings)
                {
                    throw new InvalidDataException("A .cas file's turbo chunks need a pwms chunk before them.");
                }

                AtariTurboSignal? signal = type[3] switch
                {
                    (byte)'c' => new(AtariTurboKind.Signals, settings, data.ToArray()),
                    (byte)'d' => new(AtariTurboKind.Bytes, settings, data.ToArray(), (byte)aux, (byte)(aux >> 8)),
                    (byte)'l' => new(AtariTurboKind.States, settings, data.ToArray()),
                    _ => null
                };

                if (signal is not null)
                {
                    int silence = signal.Kind == AtariTurboKind.Bytes ? 0 : aux;
                    blocks.Add(new(Gap(blocks, silence, turbo: true), baud, [], Durations: null, signal));
                }
            }
        }

        return new(blocks, description ?? "");
    }

    /// <summary>
    ///  Writes the tape as a <c>.cas</c> file, with a <c>baud</c> chunk wherever the rate changes and a <c>pwms</c>
    ///  chunk wherever the turbo settings do.
    /// </summary>
    /// <returns>The file.</returns>
    public byte[] ToCas()
    {
        using MemoryStream stream = new();
        byte[] description = Encoding.Latin1.GetBytes(Description);
        Chunk(stream, "FUJI"u8, 0, description.AsSpan(0, Math.Min(description.Length, ushort.MaxValue - 3)));
        int baud = 0;
        AtariTurboSettings turbo = default;
        foreach (AtariTapeBlock block in _blocks)
        {
            if (block.Turbo is { } signal)
            {
                Turbo(stream, block.Gap, signal, ref turbo);
                continue;
            }

            int gap = block.Gap;
            for (; gap > ushort.MaxValue; gap -= ushort.MaxValue) { Chunk(stream, "data"u8, ushort.MaxValue, []); }
            if (block.Durations is { } durations)
            {
                byte[] data = new byte[durations.Length * 2];
                for (int i = 0; i < durations.Length; i++)
                {
                    BinaryPrimitives.WriteUInt16LittleEndian(data.AsSpan(i * 2), durations[i]);
                }

                Chunk(stream, "fsk "u8, gap, data);
                continue;
            }

            if (block.Baud != baud)
            {
                baud = block.Baud;
                Chunk(stream, "baud"u8, baud, []);
            }

            Chunk(stream, "data"u8, gap, block.Data);
        }

        return stream.ToArray();
    }

    /// <summary>
    ///  Replaces the blocks from an index on with new ones, as recording over the rest of the tape does. The
    ///  sound track goes from there on too.
    /// </summary>
    /// <param name="index">The first block to replace.</param>
    /// <param name="blocks">The new blocks.</param>
    /// <exception cref="InvalidOperationException">The tape is write-protected.</exception>
    public void Record(int index, IEnumerable<AtariTapeBlock> blocks)
    {
        if (_writeProtected) { throw new InvalidOperationException("The tape is write-protected."); }
        _blocks.RemoveRange(index, _blocks.Count - index);
        Sound = Sound?.Until(Duration);
        _blocks.AddRange(blocks);
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Adds a block to the end, as recording does.
    /// </summary>
    /// <param name="block">The block.</param>
    public void Append(AtariTapeBlock block)
    {
        if (_writeProtected) { throw new InvalidOperationException("The tape is write-protected."); }
        _blocks.Add(block);
        IsDirty = true;
        Version++;
    }

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToCas());

    /// <summary>
    ///  Records that the tape was saved to an image that holds it.
    /// </summary>
    public void MarkSaved() => IsDirty = false;

    /// <summary>
    ///  Records that the tape differs from its image.
    /// </summary>
    public void MarkChanged() => IsDirty = true;

    // A block's gap, with that of a full empty block before it, which ToCas writes for a gap longer than a field holds.
    private static int Gap(List<AtariTapeBlock> blocks, int gap, bool turbo)
    {
        if (blocks is not [.., { Data.Length: 0, Durations: null or [] } last]
            || last.Gap < ushort.MaxValue
            || last.Turbo is not null != turbo
            || last.Turbo is { Data.IsEmpty: false }
            || gap > int.MaxValue - last.Gap)
        {
            return gap;
        }

        blocks.RemoveAt(blocks.Count - 1);
        return gap + last.Gap;
    }

    private static void Turbo(Stream stream, int silence, AtariTurboSignal signal, ref AtariTurboSettings last)
    {
        if (signal.Settings != last)
        {
            last = signal.Settings;
            byte[] rate = new byte[2];
            BinaryPrimitives.WriteUInt16LittleEndian(rate, (ushort)last.Rate);
            Chunk(stream, "pwms"u8, (last.FallsFirst ? 1 : 2) | (last.HighBitFirst ? 4 : 0), rate);
        }

        for (; silence > ushort.MaxValue; silence -= ushort.MaxValue) { Chunk(stream, "pwml"u8, ushort.MaxValue, []); }
        if (signal.Kind == AtariTurboKind.Bytes)
        {
            // Its lengths are where the others' silence is, so a silence is a chunk of its own.
            if (silence != 0) { Chunk(stream, "pwml"u8, silence, []); }
            int lengths = signal.ZeroLength | (signal.OneLength << 8);
            Chunk(stream, "pwmd"u8, lengths, signal.Data, lengths);
            return;
        }

        ReadOnlySpan<byte> type = signal.Kind == AtariTurboKind.Signals ? "pwmc"u8 : "pwml"u8;
        Chunk(stream, type, silence, signal.Data);
    }

    // A chunk longer than its 16-bit length holds goes as several, the rest with no gap: the same signal, unbroken.
    private static void Chunk(Stream stream, ReadOnlySpan<byte> type, int aux, ReadOnlySpan<byte> data, int restAux = 0)
    {
        Span<byte> header = stackalloc byte[8];
        type.CopyTo(header);
        do
        {
            // 65,532: whole two-byte durations, and an even number of them, so the next fsk chunk starts on space
            // as the run it continues does, and whole turbo signals of three bytes.
            int length = Math.Min(data.Length, ushort.MaxValue - 3);
            BinaryPrimitives.WriteUInt16LittleEndian(header[4..], (ushort)length);
            BinaryPrimitives.WriteUInt16LittleEndian(header[6..], (ushort)Math.Clamp(aux, 0, ushort.MaxValue));
            stream.Write(header);
            stream.Write(data[..length]);
            data = data[length..];
            aux = restAux;
        }
        while (!data.IsEmpty);
    }
}
