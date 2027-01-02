// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Teletype;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The ADM-3A-style serial terminal on the 88-2SIO or 88-SIO.
/// </summary>
public sealed class AltairTerminal : SerialTerminal
{
    /// <inheritdoc cref="SerialTerminal.Columns"/>
    public new const int Columns = SerialTerminal.Columns;

    /// <inheritdoc cref="SerialTerminal.Rows"/>
    public new const int Rows = SerialTerminal.Rows;

    /// <inheritdoc cref="SerialTerminal.LinesPerRow"/>
    public new const int LinesPerRow = SerialTerminal.LinesPerRow;

    /// <inheritdoc cref="SerialTerminal.PixelsPerCharacter"/>
    public new const int PixelsPerCharacter = SerialTerminal.PixelsPerCharacter;

    /// <summary>
    ///  Connects the terminal to the serial board.
    /// </summary>
    /// <param name="line">The serial port.</param>
    /// <param name="teletype">The Teletype in place of the screen, or null for the screen.</param>
    internal AltairTerminal(ISerialLine line, Teletype33? teletype = null) : base(line, AltairTiming.CyclesPerFrame, teletype)
    {
    }
}
