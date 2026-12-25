// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Ricoh RP5C15 real-time clock: the counters, and a second bank with the alarm, the clock output's rate and the
///  bit that rounds the seconds.
/// </summary>
/// <remarks>
///  <para>
///   Written from Ricoh's data sheet (EK-086-9908, June 1995).
///  </para>
/// </remarks>
public sealed class Rp5c15 : RicohClock
{
    // The settings bank's register that rounds to the nearest minute.
    private const int Adjust = 0x1;

    /// <summary>
    ///  Creates the clock, running from midnight, January 1, of year 0.
    /// </summary>
    public Rp5c15()
        : base([0x7, 0x0, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0x0, 0x1, 0x3, 0x0], modeBits: 0xD)
    {
    }

    /// <inheritdoc/>
    private protected override void WriteBank(int bank, int register, byte value)
    {
        if (bank == 1 && register == Adjust)
        {
            if ((value & 1) != 0) { AdjustSeconds(); }
            return;
        }

        base.WriteBank(bank, register, value);
    }
}
