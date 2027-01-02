// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ISM's read side for MFM: it finds a mark after a sync field and makes bytes of the times between pulses.
/// </summary>
/// <remarks>
///  <para>
///   The chip looks for 32 pairs of the shortest cells, as a run of zeros has, and the first longer cell after them must
///   be in a mark: a byte with a clock pulse missing. If it is not, the search starts again [1, "Error Correction"].
///   From a mark on, every eight bits are a byte, until the read ends.
///  </para>
///  <para>
///   The parameters say which times are cells of 2, 3 and 4 units: up to <c>MIN</c> + <c>xSx</c>, <c>xLx</c> more, and
///   <c>RPT</c> more, where the first letter is the cell before, short or long, and the last the cell after
///   [1, "Parameter RAM"]. The cell after is always taken as long here, and the correction the chip makes for a drive's
///   uneven speed and pulses is not modeled, as the drives here have neither.
///  </para>
///  <para>
///   Reference: [1] <em>SWIM Chip User's Reference</em>, revision 1.5 (Apple, January 1988).
///  </para>
/// </remarks>
[Stateful]
internal sealed partial class IsmReader
{
    /// <summary>
    ///  Marks a byte read as a mark.
    /// </summary>
    public const int Mark = 0x100;

    private const int None = -1;
    private const int SyncCells = 64;
    private const int BitsPerByte = 16;
    private const int NotSynchronized = -1;

    // What the chip's own delays add to the parameters, in half clocks.
    private const int MinimumDelay = 6;
    private const int Delay = 4;

    private int _syncCells;

    // The clock and data bits of the byte so far, after the one before it, and how many of the byte's there are.
    private uint _bits;
    private int _bitCount = NotSynchronized;
    private bool _isFirstByte;
    private bool _wasLong;

    /// <summary>
    ///  Starts to look for a mark.
    /// </summary>
    public void Start()
    {
        _syncCells = 0;
        _bitCount = NotSynchronized;
        _wasLong = false;
    }

    /// <summary>
    ///  Takes the time from one pulse to the next.
    /// </summary>
    /// <param name="halfClocks">The time, in half clocks.</param>
    /// <param name="parameters">The chip's sixteen parameters.</param>
    /// <param name="read">The byte it completes, with <see cref="Mark"/> for a mark, or -1 for none.</param>
    /// <returns>The error it is, if any.</returns>
    public IsmErrors Cell(long halfClocks, ReadOnlySpan<byte> parameters, out int read)
    {
        read = None;
        long minimum = parameters[(int)IsmParameter.Minimum] + MinimumDelay;
        long isShort = minimum + Delay + parameters[(int)(_wasLong ? IsmParameter.LSL : IsmParameter.SSL)];
        long isMedium = isShort + Delay + parameters[(int)(_wasLong ? IsmParameter.LLL : IsmParameter.SLL)];
        long isLong = isMedium + Delay + parameters[(int)IsmParameter.Repeat];
        int units = halfClocks < isShort ? 2 : halfClocks < isMedium ? 3 : 4;
        _wasLong = units != 2;
        if (_bitCount == NotSynchronized)
        {
            FindSync(halfClocks < minimum ? 0 : units);
            return IsmErrors.None;
        }

        while (--units > 0) { AddBit(bit: 0, ref read); }
        AddBit(bit: 1, ref read);
        return halfClocks < minimum
            ? IsmErrors.TooNarrow
            : halfClocks > isLong ? IsmErrors.TooWide : IsmErrors.None;
    }

    // The pulses in a run of zeros are clocks. The first longer cell may be the start of a mark.
    private void FindSync(int units)
    {
        if (units == 2)
        {
            _syncCells++;
            return;
        }

        bool found = units != 0 && _syncCells >= SyncCells;
        _syncCells = 0;
        if (!found) { return; }
        _isFirstByte = true;

        // The cell's first unit ends the last zero, and the rest are the byte's.
        _bits = 1;
        _bitCount = units - 1;
    }

    private void AddBit(uint bit, ref int read)
    {
        if (_bitCount == NotSynchronized) { return; }
        _bits = (_bits << 1) | bit;
        if (++_bitCount < BitsPerByte) { return; }
        _bitCount = 0;

        // The data bits are the even ones. A mark has no clock between two data bits of 0.
        byte value = 0;
        bool isMark = false;
        for (int position = BitsPerByte - 2; position >= 0; position -= 2)
        {
            uint cell = _bits >> position;
            value = (byte)((value << 1) | (int)(cell & 1));
            isMark |= (cell & 7) == 0;
        }

        if (_isFirstByte && !isMark)
        {
            Start();
            return;
        }

        _isFirstByte = false;
        read = isMark ? value | Mark : value;
    }
}
