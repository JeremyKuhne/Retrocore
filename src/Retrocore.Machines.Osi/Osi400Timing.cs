// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Osi;

/// <summary>
///  The Model 400's clock and its serial terminal's timing.
/// </summary>
/// <remarks>
///  <para>
///   The CPU clock is an assumption at 1 MHz, the rate the OSI 400 manual designs the board for: the 1702A PROM's
///   700 ns access time "implies approximately 1MHz clock operation" (page A-4), the 6800 "is rated at 1MHz typical"
///   (page A-4), and the 6502's clock is trimmed for 700 kHz to 1 MHz at final test (page B-10). Neither the 6502's
///   resistor-and-capacitor clock nor the 6800's 74123 is crystal controlled as built (a crystal on the 6502's pin 37
///   is an option, page A-3), so a real board's rate varies. With a 6800 or 6501, the 74123 doubles phase 2 while A15
///   is high, so cycles above <c>$7FFF</c>, such as the monitor's, take 1.5 µs (page B-10).
///  </para>
/// </remarks>
public static class Osi400Timing
{
    /// <summary>
    ///  The CPU clock, in hertz.
    /// </summary>
    public const int ClockHertz = 1_000_000;

    /// <summary>
    ///  The machine's clock, in hertz: half microseconds, which a 1.5 µs cycle has three of.
    /// </summary>
    public const int TickHertz = 2 * ClockHertz;

    /// <summary>
    ///  The microseconds, CPU cycles that aren't stretched, in one of the terminal's 60 Hz frames.
    /// </summary>
    public const int CyclesPerFrame = ClockHertz / 60;

    /// <summary>
    ///  The bits of a character on the line in the format OSI's monitors set (<c>ACIA_TERMINAL_FORMAT</c>, control
    ///  <c>$B1</c>): a start bit, 8 data bits and 2 stop bits.
    /// </summary>
    public const int BitsPerCharacter = 11;

    /// <summary>
    ///  Gets the microseconds, CPU cycles that aren't stretched, one character takes on the line.
    /// </summary>
    /// <param name="baud">The baud rate.</param>
    /// <returns>The cycles.</returns>
    public static int CyclesPerCharacter(int baud)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baud);
        return ClockHertz * BitsPerCharacter / baud;
    }
}
