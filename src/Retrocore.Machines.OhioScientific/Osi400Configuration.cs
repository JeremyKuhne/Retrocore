// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.OhioScientific;

/// <summary>
///  The Model 400's serial terminal and optional parallel interface.
/// </summary>
public sealed record Osi400Configuration
{
    /// <summary>
    ///  Gets the terminal's baud rate, from 1 to 9600.
    /// </summary>
    public int BaudRate { get; init; } = 9600;

    /// <summary>
    ///  Gets whether a 6821 PIA is fitted and decoded at <c>$FD00</c>.
    /// </summary>
    public bool Pia { get; init; }

    /// <summary>
    ///  Checks the terminal configuration.
    /// </summary>
    internal void Validate()
    {
        if (BaudRate is < 1 or > 9600)
        {
            throw new ArgumentException("baudRate must be between 1 and 9600.");
        }
    }
}
