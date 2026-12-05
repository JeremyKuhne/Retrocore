// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The ADM-3A-style serial terminal on the 88-2SIO or 88-SIO.
/// </summary>
public sealed class AltairTerminal : SerialTerminal
{
    /// <summary>
    ///  Connects the terminal to the serial board.
    /// </summary>
    /// <param name="line">The serial port.</param>
    internal AltairTerminal(ISerialLine line) : base(line, AltairTiming.CyclesPerFrame)
    {
    }
}
