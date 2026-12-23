// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The STE's Microwire port, a serial line out to the <see cref="Lmc1992"/>: a data register at <c>$FF8922</c> and a
///  mask at <c>$FF8924</c> that says which of its bits are sent.
/// </summary>
/// <remarks>
///  <para>
///   Writing the data sends it, the highest bit first, in about 16 microseconds, a bit in each. Both registers shift
///   while it does, so a read sees them on their way, and the mask ends as it began. The document says so of the data
///   too, but TOS 1.06 and 1.62 wait for it to read 0 before they send more, so 0s are what is shifted into it here.
///   Writes to either have to wait until all is sent, and are taken to be lost.
///  </para>
///  <para>
///   Reference: <em>STE Developer Addendum</em> (Atari, 25 May 1989), "MICROWIRE Interface".
///  </para>
/// </remarks>
public sealed class StMicrowire
{
    private const int Bits = 16;
    private const int ClocksPerBit = 8;

    private ushort _data;
    private ushort _mask;

    // The bits left to send, the clocks into the one being sent, and those sent so far and their number.
    private int _left;
    private int _clocks;
    private int _sent;
    private int _count;

    /// <summary>
    ///  Gets the volume and tone control.
    /// </summary>
    public Lmc1992 Volume { get; } = new();

    /// <summary>
    ///  Gets whether a word is being sent.
    /// </summary>
    public bool IsSending => _left != 0;

    /// <summary>
    ///  Gets the data register as it is now.
    /// </summary>
    internal ushort Data => _data;

    /// <summary>
    ///  Gets the mask register as it is now.
    /// </summary>
    internal ushort Mask => _mask;

    /// <summary>
    ///  Writes the data register, which sends it.
    /// </summary>
    /// <param name="value">The word.</param>
    internal void WriteData(ushort value)
    {
        if (IsSending) { return; }
        _data = value;
        _left = Bits;
        _clocks = _sent = _count = 0;
    }

    /// <summary>
    ///  Writes the mask register.
    /// </summary>
    /// <param name="value">The word.</param>
    internal void WriteMask(ushort value)
    {
        if (!IsSending) { _mask = value; }
    }

    /// <summary>
    ///  Ends a word that is being sent and clears both registers, as the reset line does.
    /// </summary>
    internal void Reset() => _left = _data = _mask = 0;

    /// <summary>
    ///  Runs the line.
    /// </summary>
    /// <param name="clocks">The 68000's clocks.</param>
    internal void Advance(long clocks)
    {
        while (IsSending && clocks > 0)
        {
            int step = (int)Math.Min(clocks, ClocksPerBit - _clocks);
            clocks -= step;
            _clocks += step;
            if (_clocks < ClocksPerBit) { return; }
            _clocks = 0;
            if ((_mask & 0x8000) != 0)
            {
                _sent = (_sent << 1) | (_data >> 15);
                _count++;
            }

            _data <<= 1;
            _mask = ushort.RotateLeft(_mask, 1);
            if (--_left == 0) { Volume.Receive(_sent, _count); }
        }
    }
}
