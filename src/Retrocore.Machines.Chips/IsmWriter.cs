// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ISM's write side for MFM: it makes pulses of bytes, by its trans-space rules.
/// </summary>
/// <remarks>
///  <para>
///   A 1 is a pulse in the middle of its bit, and two 0s in a row have one between them. A mark drops the pulse before
///   the last 0 of a 1 and three 0s [1, "MFM Encoding" and the trans-space machine]. So pulses are 2, 3 or 4 units
///   apart, which the chip makes of its parameters <c>TIME1</c>, and <c>TIME0</c> for each unit past 2. The early and
///   late pulses it writes against the disk's crowding are not modeled.
///  </para>
///  <para>
///   Reference: [1] <em>SWIM Chip User's Reference</em>, revision 1.5 (Apple, January 1988).
///  </para>
/// </remarks>
[Stateful]
internal sealed partial class IsmWriter
{
    private const int UnitsPerByte = 16;

    // What the chip's own delays add to the parameters, in half clocks.
    private const int Delay = 4;

    // The byte's units still to send, the next in bit 15: a clock and a data bit for each of its bits.
    private uint _units;
    private int _unitCount;
    private int _lastBits;
    private int _sincePulse;

    /// <summary>
    ///  Gets whether the byte is all sent.
    /// </summary>
    public bool IsEmpty => _unitCount == 0;

    /// <summary>
    ///  Starts a write.
    /// </summary>
    public void Start()
    {
        _unitCount = 0;
        _lastBits = 0;
        _sincePulse = 0;
    }

    /// <summary>
    ///  Takes the next byte to send.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <param name="isMark">Whether it is a mark.</param>
    public void Load(byte value, bool isMark)
    {
        _units = 0;
        for (int bit = 7; bit >= 0; bit--)
        {
            int data = (value >> bit) & 1;
            bool isDropped = isMark && _lastBits == 0b100;
            bool isClock = data == 0 && (_lastBits & 1) == 0 && !isDropped;
            _units = (_units << 2) | (isClock ? 2u : 0u) | (uint)data;
            _lastBits = ((_lastBits << 1) | data) & 7;
        }

        _unitCount = UnitsPerByte;
    }

    /// <summary>
    ///  Sends the next unit.
    /// </summary>
    /// <param name="parameters">The chip's sixteen parameters.</param>
    /// <param name="pulse">Whether it ends with a pulse.</param>
    /// <returns>The time it takes, in half clocks.</returns>
    public int Send(ReadOnlySpan<byte> parameters, out bool pulse)
    {
        _unitCount--;
        pulse = (_units >> _unitCount & 1) != 0;
        int shortest = parameters[(int)IsmParameter.Time1] + Delay;
        _sincePulse++;
        int time = _sincePulse switch
        {
            1 => shortest / 2,
            2 => shortest - (shortest / 2),
            _ => parameters[(int)IsmParameter.Time0] + Delay
        };

        if (pulse) { _sincePulse = 0; }
        return time;
    }
}
