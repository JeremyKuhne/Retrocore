// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  Plays a tape's blocks as the signal on it: levels and how long each lasts, in order.
/// </summary>
/// <remarks>
///  <para>
///   The blocks, their timing and the rules for the level between them are the <i>TZX Format</i>'s, revision 1.20. A
///   standard block has the ROM's own timing (<i>The Complete Spectrum ROM Disassembly</i>, "The 'SA-BYTES'
///   subroutine"): a pilot tone, two short pulses, and two equal pulses to a bit, a 1's twice as long as a 0's.
///  </para>
///  <para>
///   A tape without a choice made plays on through a Select block. Blocks that only describe the tape are passed over,
///   as are those for the Commodore 64 and snapshots. A CSW recording can't be played.
///  </para>
///  <para>
///   Where the tape stops, the level first stays as it is for a millisecond, so that the last pulse ends with an edge.
///   A tape whose jumps go back to a block with sound never ends.
///  </para>
/// </remarks>
/// <param name="tape">The tape.</param>
/// <param name="is48K">
///  Whether the machine is in the 48K mode, in which a "stop the tape if in 48K mode" block stops; null for always.
/// </param>
internal sealed class SpectrumTapeSignal(SpectrumTape tape, Func<bool>? is48K = null)
{
    /// <summary>
    ///  The units of time a second has: the T-states of the 48K machine.
    /// </summary>
    public const int UnitsPerSecond = 3_500_000;

    private const int Millisecond = UnitsPerSecond / 1000;
    private const int Pilot = 2168;
    private const int FirstSync = 667;
    private const int SecondSync = 735;
    private const int Zero = 855;
    private const int One = 1710;
    private const int HeaderPilot = 8063;
    private const int DataPilot = 3223;

    // The blocks and pulses of no length, one after another, that end the tape: jumps can go round for ever without a
    // sound, but no useful tape has a loop that takes as many.
    private const int MostSilent = 5_000_000;

    // The level of the next pulse.
    private bool _level;

    /// <summary>
    ///  Gets the number of the block that plays, from 0.
    /// </summary>
    public int Block { get; private set; }

    /// <summary>
    ///  Gets whether the tape has a block that can't be played.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>Whether it has.</returns>
    public static bool HasUnplayable(SpectrumTape tape) => tape.Blocks.Any(block => block.Span[0] == 0x18);

    /// <summary>
    ///  Plays the tape from its start.
    /// </summary>
    /// <returns>Each level and its length, which is 0 where the tape tells the player to stop.</returns>
    public IEnumerable<(bool Level, int Length)> Play()
    {
        IReadOnlyList<ReadOnlyMemory<byte>> blocks = tape.Blocks;
        (int Start, int Left) loop = (0, 0);
        (int Block, int Index)? call = null;
        int silent = 0;
        _level = false;
        for (Block = 0; Block < blocks.Count;)
        {
            ReadOnlyMemory<byte> body = blocks[Block].Slice(1);
            int next = Block + 1;
            switch (blocks[Block].Span[0])
            {
                case 0x23:
                    next = Block + (short)Word(body, 0);
                    break;

                case 0x24:
                    loop = (next, Word(body, 0));
                    break;

                case 0x25:
                    if (--loop.Left > 0) { next = loop.Start; }
                    break;

                case 0x26:
                    if (Word(body, 0) > 0)
                    {
                        call = (Block, 0);
                        next = Block + (short)Word(body, 2);
                    }

                    break;

                case 0x27:
                    if (call is { } from)
                    {
                        ReadOnlyMemory<byte> calls = blocks[from.Block].Slice(1);
                        int index = from.Index + 1;
                        call = index < Word(calls, 0) ? (from.Block, index) : null;
                        next = from.Block + (call is null ? 1 : (short)Word(calls, 2 + (index * 2)));
                    }

                    break;

                case 0x2A when is48K?.Invoke() ?? true:
                    silent = 0;
                    yield return (_level, Millisecond);
                    yield return (_level, 0);
                    break;

                case 0x2B:
                    _level = body.Span[4] != 0;
                    break;

                default:
                    foreach ((bool Level, int Length) pulse in Sound(blocks[Block].Span[0], body))
                    {
                        // Only a pause of no length stops the tape; a pulse of none just turns the level.
                        if (pulse.Length == 0 && blocks[Block].Span[0] != 0x20)
                        {
                            if (++silent > MostSilent) { break; }
                            continue;
                        }

                        silent = 0;
                        yield return pulse;
                    }

                    break;
            }

            if (++silent > MostSilent || next < 0) { break; }
            Block = next;
        }

        // The last pulse ends with an edge.
        Block = blocks.Count;
        yield return (_level, Millisecond);
    }

    private IEnumerable<(bool Level, int Length)> Sound(byte id, ReadOnlyMemory<byte> body) => id switch
    {
        0x10 => Data(
            body[4..],
            body.Length > 4 && body.Span[4] < 0x80 ? HeaderPilot : DataPilot,
            Pilot,
            [FirstSync, SecondSync],
            (Zero, One),
            lastBits: 8,
            Word(body, 0)),
        0x11 => Data(
            body[0x12..],
            Word(body, 0x0A),
            Word(body, 0),
            [Word(body, 2), Word(body, 4)],
            (Word(body, 6), Word(body, 8)),
            body.Span[0x0C],
            Word(body, 0x0D)),
        0x12 => Tone(Word(body, 2), Word(body, 0)),
        0x13 => Enumerable.Range(0, body.Span[0]).Select(index => Pulse(Word(body, 1 + (index * 2)))),
        0x14 => Data(body[0x0A..], 0, 0, [], (Word(body, 0), Word(body, 2)), body.Span[4], Word(body, 5)),
        0x15 => Samples(body),
        0x19 => Symbols(body),
        0x20 => Word(body, 0) == 0 ? [(_level, Millisecond), (_level, 0)] : Pause(Word(body, 0)),
        _ => []
    };

    private (bool, int) Pulse(int length)
    {
        bool level = _level;
        _level = !level;
        return (level, length);
    }

    private IEnumerable<(bool, int)> Tone(int pulses, int length)
    {
        for (int i = 0; i < pulses; i++) { yield return Pulse(length); }
    }

    private IEnumerable<(bool, int)> Data(
        ReadOnlyMemory<byte> data,
        int pilotPulses,
        int pilot,
        int[] syncs,
        (int Zero, int One) bits,
        int lastBits,
        int pause)
    {
        for (int i = 0; i < pilotPulses; i++) { yield return Pulse(pilot); }
        foreach (int sync in syncs) { yield return Pulse(sync); }
        for (int bit = 0; bit < BitCount(data, lastBits); bit++)
        {
            int length = Bit(data, bit) ? bits.One : bits.Zero;
            yield return Pulse(length);
            yield return Pulse(length);
        }

        foreach ((bool, int) part in Pause(pause)) { yield return part; }
    }

    // A pause ends the pulse before it, with a millisecond of the other level, and then is low.
    private IEnumerable<(bool, int)> Pause(int milliseconds)
    {
        if (milliseconds == 0) { yield break; }
        yield return (_level, Millisecond);
        _level = false;
        if (milliseconds > 1) { yield return (false, (milliseconds - 1) * Millisecond); }
    }

    private IEnumerable<(bool, int)> Samples(ReadOnlyMemory<byte> body)
    {
        int length = Word(body, 0);
        ReadOnlyMemory<byte> data = body[8..];
        for (int sample = 0; sample < BitCount(data, body.Span[4]); sample++)
        {
            _level = Bit(data, sample);
            yield return (_level, length);
        }

        foreach ((bool, int) part in Pause(Word(body, 2))) { yield return part; }
    }

    // A generalized data block: symbols of several pulses each, runs of them first and then a stream of bits.
    private IEnumerable<(bool, int)> Symbols(ReadOnlyMemory<byte> body)
    {
        int runs = Long(body, 6);
        int pilotPulses = body.Span[0x0A];
        int pilotSymbols = body.Span[0x0B] is var pilots && pilots == 0 ? 0x100 : pilots;
        int count = Long(body, 0x0C);
        int dataPulses = body.Span[0x10];
        int dataSymbols = body.Span[0x11] is var symbols && symbols == 0 ? 0x100 : symbols;
        int offset = 0x12;
        if (runs > 0)
        {
            ReadOnlyMemory<byte> alphabet = body[offset..];
            offset += ((2 * pilotPulses) + 1) * pilotSymbols;
            for (int run = 0; run < runs; run++, offset += 3)
            {
                // A run of no repetitions is given as a pulse of no length, which Play counts.
                int repetitions = Word(body, offset + 1);
                if (repetitions == 0) { yield return (_level, 0); }
                for (int i = 0; i < repetitions; i++)
                {
                    foreach ((bool, int) pulse in Symbol(alphabet, body.Span[offset], pilotPulses))
                    {
                        yield return pulse;
                    }
                }
            }
        }

        if (count > 0)
        {
            ReadOnlyMemory<byte> alphabet = body[offset..];
            ReadOnlyMemory<byte> data = body[(offset + (((2 * dataPulses) + 1) * dataSymbols))..];
            int bits = dataSymbols == 1 ? 0 : BitOperations.Log2((uint)(dataSymbols - 1)) + 1;
            for (int index = 0; index < count; index++)
            {
                int symbol = 0;
                for (int bit = 0; bit < bits; bit++)
                {
                    symbol = (symbol << 1) | (Bit(data, (index * bits) + bit) ? 1 : 0);
                }

                foreach ((bool, int) pulse in Symbol(alphabet, symbol, dataPulses)) { yield return pulse; }
            }
        }

        foreach ((bool, int) part in Pause(Word(body, 4))) { yield return part; }
    }

    private IEnumerable<(bool, int)> Symbol(ReadOnlyMemory<byte> alphabet, int symbol, int pulses)
    {
        int offset = symbol * ((2 * pulses) + 1);
        _level = (alphabet.Span[offset] & 3) switch
        {
            0 => _level,
            1 => !_level,
            2 => false,
            _ => true
        };

        // A symbol can be no more than a level. Play counts what has no length.
        if (pulses == 0 || Word(alphabet, offset + 1) == 0)
        {
            yield return (_level, 0);
            yield break;
        }

        for (int i = 0; i < pulses && Word(alphabet, offset + 1 + (i * 2)) is var length && length != 0; i++)
        {
            yield return Pulse(length);
        }
    }

    private static int BitCount(ReadOnlyMemory<byte> data, int lastBits) =>
        data.IsEmpty ? 0 : ((data.Length - 1) * 8) + (lastBits is 0 or > 8 ? 8 : lastBits);

    private static bool Bit(ReadOnlyMemory<byte> data, int bit) => (data.Span[bit >> 3] & (0x80 >> (bit & 7))) != 0;

    private static int Word(ReadOnlyMemory<byte> bytes, int offset) =>
        BinaryPrimitives.ReadUInt16LittleEndian(bytes.Span[offset..]);

    private static int Long(ReadOnlyMemory<byte> bytes, int offset) =>
        BinaryPrimitives.ReadInt32LittleEndian(bytes.Span[offset..]);
}
