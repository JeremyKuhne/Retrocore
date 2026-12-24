// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  What the cable on the Color Computer's serial I/O port connects its input, PIA 1's PB0, to.
/// </summary>
public enum CocoSerialCable
{
    /// <summary>
    ///  A serial printer's busy line, low while it is ready, as Color BASIC's printer output waits for, and always low
    ///  with no printer connected.
    /// </summary>
    Printer,

    /// <summary>
    ///  The data of a line from another computer or a modem: idle at a mark (high), carrying the characters sent to
    ///  the port.
    /// </summary>
    Line
}
