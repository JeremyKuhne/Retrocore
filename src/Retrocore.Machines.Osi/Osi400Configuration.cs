// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Osi;

/// <summary>
///  How a Model 400 is built: its serial port's speed and whether the optional PIA is fitted.
/// </summary>
public sealed record Osi400Configuration
{
    /// <summary>
    ///  The fastest baud rate the OSI 400 manual gives for the board's terminal interfaces.
    /// </summary>
    public const int MaximumBaudRate = 9600;

    /// <summary>
    ///  Gets the serial port's baud rate, from 1 to <see cref="MaximumBaudRate"/>: a 555 timer clocks the ACIA at 16
    ///  times it, and both the 20 mA and RS-232C interfaces are usable to 9600 baud (OSI 400 manual, page A-11).
    /// </summary>
    public int BaudRate { get; init; } = MaximumBaudRate;

    /// <summary>
    ///  Gets whether a PIA (a 6820 or 6821) is fitted at IC-A and decoded at <c>$FD00-$FDFF</c>, as the manual's PIA
    ///  decoder (Diagram 1) places it.
    /// </summary>
    public bool Pia { get; init; }

    /// <summary>
    ///  Checks the configuration.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The baud rate is out of range.</exception>
    internal void Validate()
    {
        if (BaudRate is < 1 or > MaximumBaudRate)
        {
            throw new ArgumentOutOfRangeException(
                nameof(BaudRate), BaudRate, $"The baud rate is from 1 to {MaximumBaudRate}.");
        }
    }
}
