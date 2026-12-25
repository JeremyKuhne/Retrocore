// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;
using System.Text;

namespace Retrocore.Media.Floppy;

/// <summary>
///  A KryoFlux stream file: what the KryoFlux read from one track, several revolutions of it.
/// </summary>
/// <remarks>
///  <para>
///   The format is as the "KryoFlux Stream File Documentation" gives it (Jean Louis-Guérin, revision 1.1, 2013). A
///   stream is blocks, each named by its first byte. Most are of the <i>stream buffer</i>, and hold the time from one
///   flux transition to the next in ticks of the sample clock. Those that start with <c>$0D</c> are not. Some of
///   them tell where in the buffer the index passed, by its position, and may come well before or after it.
///  </para>
/// </remarks>
internal sealed class KryoFluxStream
{
    private const byte Nop1 = 0x08;
    private const byte Nop2 = 0x09;
    private const byte Nop3 = 0x0A;
    private const byte Overflow = 0x0B;
    private const byte Flux3 = 0x0C;
    private const byte OutOfBuffer = 0x0D;

    private const byte StreamInfo = 0x01;
    private const byte Index = 0x02;
    private const byte StreamEnd = 0x03;
    private const byte Information = 0x04;
    private const byte EndOfFile = 0x0D;

    // "Clock Frequencies": the master clock, 18.432 MHz * 73 / 14 / 2, over 2.
    private const double DefaultSampleClock = 18_432_000.0 * 73 / 14 / 2 / 2;

    // A hundred revolutions at 300 rpm, more than anyone reads of a track. A stream of long intervals decodes to as many
    // cells as its time holds, however short it is.
    private const double LongestNanoseconds = 20e9;

    private readonly byte[] _stream;

    private KryoFluxStream(byte[] stream) => _stream = stream;

    /// <summary>
    ///  Gets the length of a tick of the sample clock in nanoseconds.
    /// </summary>
    internal double TickNanoseconds { get; private set; } = 1e9 / DefaultSampleClock;

    /// <summary>
    ///  Gets when the index passed, in ticks from the stream's start.
    /// </summary>
    internal IReadOnlyList<double> IndexTicks { get; private set; } = [];

    /// <summary>
    ///  Gets whether the KryoFlux says that it lost some of what it read, or found no index.
    /// </summary>
    internal bool HasFailed { get; private set; }

    /// <summary>
    ///  Gets whether a file starts as a stream does, with a block that is not of the stream buffer.
    /// </summary>
    /// <param name="stream">The file's bytes.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsStream(ReadOnlySpan<byte> stream) => stream is [OutOfBuffer, _, _, _, ..]
        && BinaryPrimitives.ReadUInt16LittleEndian(stream[2..]) is ushort size
        && stream[1] switch
        {
            StreamInfo or StreamEnd => size == 8,
            Index => size == 12,
            Information => size > 0 && stream.Length > 4 + size && !stream.Slice(4, size - 1).ContainsAnyExceptInRange((byte)' ', (byte)'~'),
            _ => false
        };

    /// <summary>
    ///  Gets whether a file that is named as a stream is one: it starts as one does, or with flux, which the documentation
    ///  allows too, and has a stream's end.
    /// </summary>
    /// <param name="stream">The file's bytes.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsNamedStream(ReadOnlySpan<byte> stream)
    {
        if (IsStream(stream)) { return true; }
        for (int at = 0; at + 4 <= stream.Length;)
        {
            if (stream[at] != OutOfBuffer)
            {
                at += Length(stream[at]);
                continue;
            }

            if (stream[at + 1] == StreamEnd) { return IsStream(stream[at..]); }
            if (stream[at + 1] == EndOfFile) { return false; }
            at += 4 + BinaryPrimitives.ReadUInt16LittleEndian(stream[(at + 2)..]);
        }

        return false;
    }

    /// <summary>
    ///  Reads a stream.
    /// </summary>
    /// <param name="stream">The file's bytes, which the stream keeps.</param>
    /// <returns>The stream.</returns>
    /// <exception cref="InvalidDataException">
    ///  It is not a stream, is cut short, or is too long to be a track's.
    /// </exception>
    internal static KryoFluxStream Read(byte[] stream)
    {
        if (!IsNamedStream(stream)) { throw new InvalidDataException("It is not a KryoFlux stream."); }
        KryoFluxStream read = new(stream);
        List<(uint Position, uint Counter)> indexes = [];
        bool ended = false;
        for (int at = 0; at < stream.Length;)
        {
            if (stream[at] != OutOfBuffer)
            {
                at += Length(stream[at]);
                continue;
            }

            if (at + 4 > stream.Length) { break; }

            // The end's size means nothing.
            if (stream[at + 1] == EndOfFile)
            {
                ended = true;
                break;
            }

            int size = BinaryPrimitives.ReadUInt16LittleEndian(stream.AsSpan(at + 2));
            if (at + 4 + size > stream.Length) { break; }
            ReadOnlySpan<byte> data = stream.AsSpan(at + 4, size);
            switch (stream[at + 1])
            {
                case Index when size >= 8:
                    indexes.Add((BinaryPrimitives.ReadUInt32LittleEndian(data), BinaryPrimitives.ReadUInt32LittleEndian(data[4..])));
                    break;
                case StreamEnd when size >= 8:
                    read.HasFailed |= BinaryPrimitives.ReadUInt32LittleEndian(data[4..]) != 0;
                    ended = true;
                    break;
                case Information:
                    read.ReadInformation(Encoding.ASCII.GetString(data));
                    break;
            }

            at += 4 + size;
        }

        if (!ended) { throw new InvalidDataException("The KryoFlux stream has no end, so it is cut short."); }
        if (read.Blocks().Sum(block => (long)block.Ticks) * read.TickNanoseconds > LongestNanoseconds)
        {
            throw new InvalidDataException("The KryoFlux stream is too long to be a track's.");
        }

        read.IndexTicks = read.Times([.. indexes.OrderBy(index => index.Position)]);
        return read;
    }

    /// <summary>
    ///  Reads the ticks from each flux transition to the next, the first from the stream's start.
    /// </summary>
    /// <returns>The ticks.</returns>
    internal int[] Intervals()
    {
        List<int> intervals = [with(capacity: _stream.Length)];
        long ticks = 0;
        foreach ((_, int value, bool isFlux) in Blocks())
        {
            ticks += value;
            if (!isFlux) { continue; }
            intervals.Add((int)Math.Min(ticks, int.MaxValue));
            ticks = 0;
        }

        return [.. intervals];
    }

    // When each index passed. Its position is that of the next block to be written then, and its counter the ticks since the
    // transition or the overflow before that.
    private List<double> Times((uint Position, uint Counter)[] indexes)
    {
        List<double> times = [];
        long ticks = 0;
        foreach ((uint position, int value, _) in Blocks())
        {
            while (times.Count < indexes.Length && indexes[times.Count].Position <= position)
            {
                times.Add(ticks + (double)indexes[times.Count].Counter);
            }

            ticks += value;
        }

        while (times.Count < indexes.Length) { times.Add(ticks + (double)indexes[times.Count].Counter); }
        return times;
    }

    // The stream buffer's blocks that have a time: each one's position in it, its ticks, and whether it ends in a
    // transition, which an overflow does not.
    private IEnumerable<(uint Position, int Ticks, bool IsFlux)> Blocks()
    {
        uint position = 0;
        for (int at = 0; at < _stream.Length;)
        {
            byte header = _stream[at];
            if (header == OutOfBuffer)
            {
                if (at + 4 > _stream.Length || _stream[at + 1] == EndOfFile) { yield break; }
                at += 4 + BinaryPrimitives.ReadUInt16LittleEndian(_stream.AsSpan(at + 2));
                continue;
            }

            int length = Length(header);
            if (at + length > _stream.Length) { yield break; }
            switch (header)
            {
                case < Nop1:
                    yield return (position, (header << 8) | _stream[at + 1], true);
                    break;
                case Nop1 or Nop2 or Nop3:
                    break;
                case Overflow:
                    yield return (position, 0x10000, false);
                    break;
                case Flux3:
                    yield return (position, (_stream[at + 1] << 8) | _stream[at + 2], true);
                    break;
                default:
                    yield return (position, header, true);
                    break;
            }

            position += (uint)length;
            at += length;
        }
    }

    // "Block Header": the bytes in a block of the stream buffer.
    private static int Length(byte header) => header switch
    {
        < Nop1 or Nop2 => 2,
        Nop3 or Flux3 => 3,
        _ => 1
    };

    // "KFInfo block": names and values, "name=value, name=value".
    private void ReadInformation(string information)
    {
        foreach (string item in information.Split([',', '\0'], StringSplitOptions.TrimEntries))
        {
            if (item.StartsWith("sck=", StringComparison.Ordinal)
                && double.TryParse(item.AsSpan(4), NumberStyles.Float, CultureInfo.InvariantCulture, out double clock)
                && clock is >= 1e6 and <= 1e9)
            {
                TickNanoseconds = 1e9 / clock;
            }
        }
    }
}
