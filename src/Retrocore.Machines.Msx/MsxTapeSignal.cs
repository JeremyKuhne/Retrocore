// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Msx;

/// <summary>
///  Plays a <c>.cas</c> tape as the signal the BIOS wrote: how long each half of each cycle lasts, in order.
/// </summary>
/// <remarks>
///  <para>
///   The signal is the one in the <i>MSX Technical Data Book</i> (Advanced Programming Guide, cassette) and the <i>MSX2
///   Technical Handbook</i>, chapter 5, 2.2 to 2.5, at 1200 baud: a 0 is one cycle of 1200 Hz and a 1 two of 2400 Hz,
///   each low first; a byte is a 0, its bits from the least significant, and two 1s; and a block starts with a header
///   of 2400 Hz, 16,000 cycles before a file's name and 4,000 before anything else.
///  </para>
///  <para>
///   No maker's document has the <c>.cas</c> file; this is what the files hold. Each block is the eight bytes
///   <see cref="Marker"/>, at a multiple of eight, then the block's bytes, and what is between a block's end and the
///   next multiple of eight, zeros in most files, can't be told from it, so it plays too. A block that starts with ten
///   of <c>$D3</c>, <c>$D0</c> or <c>$EA</c>, a file's name block, has the long header. Bytes before the first marker
///   don't play.
///  </para>
/// </remarks>
internal sealed class MsxTapeSignal
{
    /// <summary>
    ///  The half cycles of 2400 Hz a second has: the signal's unit of time.
    /// </summary>
    public const int UnitsPerSecond = 4800;

    /// <summary>
    ///  The cycles of a file's header.
    /// </summary>
    public const int LongHeader = 16_000;

    /// <summary>
    ///  The cycles of any other block's header.
    /// </summary>
    public const int ShortHeader = 4_000;

    // The bytes that start a file's name block, and how many of them there are.
    private const int NameRun = 10;

    // A byte's bits on the tape: a start bit, eight and two stop bits.
    private const int FrameBits = 11;

    private readonly CassetteImage _tape;

    // The half cycles left of the header, and the byte's bits, the next in bit 0, how many are left, and the half
    // cycles left of the first.
    private int _header;
    private int _frame;
    private int _bits;
    private int _halves;

    /// <summary>
    ///  Starts a tape from its first block.
    /// </summary>
    /// <param name="tape">The tape.</param>
    public MsxTapeSignal(CassetteImage tape)
    {
        _tape = tape;
        while (Position < tape.Bytes.Count && !IsMarker(tape.Bytes, Position)) { Position += Marker.Length; }
        Position = Math.Min(Position, tape.Bytes.Count);
    }

    /// <summary>
    ///  Gets what a block starts with in a <c>.cas</c> file.
    /// </summary>
    public static ReadOnlySpan<byte> Marker => [0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74];

    /// <summary>
    ///  Gets the bytes of the file played so far.
    /// </summary>
    public int Position { get; private set; }

    /// <summary>
    ///  Gets the next half cycle.
    /// </summary>
    /// <returns>Its length, 1 for 2400 Hz or 2 for 1200 Hz, or 0 at the tape's end.</returns>
    public int Next()
    {
        if (_header == 0 && _bits == 0 && !Load()) { return 0; }
        if (_header > 0)
        {
            _header--;
            return 1;
        }

        int bit = _frame & 1;
        if (--_halves == 0)
        {
            _frame >>= 1;
            _bits--;
            _halves = Halves(_frame);
        }

        return bit == 0 ? 2 : 1;
    }

    /// <summary>
    ///  Gets whether a block's marker is at a place in a file.
    /// </summary>
    /// <param name="bytes">The file.</param>
    /// <param name="index">The place.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsMarker(IReadOnlyList<byte> bytes, int index)
    {
        if (index % Marker.Length != 0 || index + Marker.Length > bytes.Count) { return false; }
        for (int i = 0; i < Marker.Length; i++)
        {
            if (bytes[index + i] != Marker[i]) { return false; }
        }

        return true;
    }

    // Takes the next header or byte.
    private bool Load()
    {
        IReadOnlyList<byte> bytes = _tape.Bytes;
        if (Position >= bytes.Count) { return false; }
        if (IsMarker(bytes, Position))
        {
            Position += Marker.Length;
            _header = 2 * (IsName(bytes, Position) ? LongHeader : ShortHeader);
            return true;
        }

        _frame = (bytes[Position++] << 1) | 0x600;
        _bits = FrameBits;
        _halves = Halves(_frame);
        return true;
    }

    private static int Halves(int frame) => (frame & 1) == 0 ? 2 : 4;

    private static bool IsName(IReadOnlyList<byte> bytes, int index)
    {
        if (index + NameRun > bytes.Count || bytes[index] is not (0xD3 or 0xD0 or 0xEA)) { return false; }
        for (int i = 1; i < NameRun; i++)
        {
            if (bytes[index + i] != bytes[index]) { return false; }
        }

        return true;
    }
}
