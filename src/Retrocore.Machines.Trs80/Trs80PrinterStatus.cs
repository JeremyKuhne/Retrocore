// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Trs80;

/// <summary>
///  The printer's status as the Models I, III and 4 read it, at <c>$37E8</c> and, on the last two, ports
///  <c>$F8</c>-<c>$FB</c>: bit 7 busy, bit 6 out of paper, bit 5 selected and bit 4 set while there is no fault. The
///  other bits read 0.
/// </summary>
/// <remarks>
///  <para>
///   The <i>Model III Technical Reference Manual</i>'s I/O port description has bit 4 the other way round, 1 for a
///   fault. The ROMs take the printer as ready when the four bits read <c>$30</c>, so it is the line's level, high
///   without one.
///  </para>
/// </remarks>
internal static class Trs80PrinterStatus
{
    private const byte Busy = 0x80;
    private const byte PaperOut = 0x40;
    private const byte Selected = 0x20;
    private const byte Works = 0x10;

    /// <summary>
    ///  Gets the status.
    /// </summary>
    /// <param name="lines">The printer's lines.</param>
    /// <returns>The byte read.</returns>
    internal static byte Read(PrinterLines lines)
    {
        int status = (lines & PrinterLines.Busy) != 0 ? Busy : 0;
        if ((lines & PrinterLines.PaperOut) != 0) { status |= PaperOut; }
        if ((lines & PrinterLines.Selected) != 0) { status |= Selected; }
        if ((lines & PrinterLines.Fault) == 0) { status |= Works; }
        return (byte)status;
    }
}
