// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The lines by which a printer on a Centronics cable answers the computer. Each is set while it is true, whatever
///  level the cable has for it.
/// </summary>
/// <remarks>
///  <para>
///   From the interface tables of Epson's <i>MX Printer Manual</i>, appendix O, and <i>FX Series Printer User's
///   Manual</i>, volume 2, appendix K.
///  </para>
/// </remarks>
[Flags]
public enum PrinterLines
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  <c>BUSY</c>, high: the printer can't take a character.
    /// </summary>
    Busy = 1,

    /// <summary>
    ///  <c>ACKNLG</c>, a low pulse: the printer has a character and can take another.
    /// </summary>
    Acknowledge = 2,

    /// <summary>
    ///  <c>PE</c>, high: the printer is out of paper.
    /// </summary>
    PaperOut = 4,

    /// <summary>
    ///  <c>SLCT</c>, high: the printer is selected.
    /// </summary>
    Selected = 8,

    /// <summary>
    ///  <c>ERROR</c>, low: the printer is out of paper, off line or has failed.
    /// </summary>
    Fault = 16
}
