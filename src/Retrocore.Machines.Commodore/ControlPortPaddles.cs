// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Commodore;

/// <summary>
///  The paddles in the 64's and 128's two control ports, whose four resistances reach the SID's two inputs through
///  the switches CIA 1's PA6 and PA7 close: port 1's pair for PA6, port 2's for PA7.
/// </summary>
internal static class ControlPortPaddles
{
    /// <summary>
    ///  Gives the SID the paddles of the ports chosen. With both, the lower resistance charges each input first.
    /// </summary>
    /// <param name="sid">The SID.</param>
    /// <param name="select">CIA 1's port A.</param>
    /// <param name="paddles">Port 1's X and Y, then port 2's, each 0-255, or <c>$FF</c> for none.</param>
    internal static void Route(Sid sid, byte select, byte[] paddles)
    {
        byte x = 0xFF;
        byte y = 0xFF;
        if ((select & 0x40) != 0)
        {
            x = Math.Min(x, paddles[0]);
            y = Math.Min(y, paddles[1]);
        }

        if ((select & 0x80) != 0)
        {
            x = Math.Min(x, paddles[2]);
            y = Math.Min(y, paddles[3]);
        }

        sid.PaddleX = x;
        sid.PaddleY = y;
    }
}
