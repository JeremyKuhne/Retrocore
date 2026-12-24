// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The kind of printer that the switches of an <see cref="Apple2GrapplerCard"/> choose, whose graphics commands its
///  firmware sends. The value is the card's status bits 6-4, where switches 2, 3 and 4 read 1 when they are off.
/// </summary>
/// <remarks>
///  <para>
///   The names are those of the Grappler+ User's Guide's table of switches.
///  </para>
/// </remarks>
public enum GrapplerPrinter
{
    /// <summary>
    ///  An Epson, or a printer with its commands: 2, 3 and 4 on.
    /// </summary>
    Epson = 0,

    /// <summary>
    ///  An NEC 8023, C.Itoh 8510 or ProWriter: 2 and 3 on.
    /// </summary>
    CItoh = 1,

    /// <summary>
    ///  A Star Micronics: 2 and 4 on.
    /// </summary>
    Star = 2,

    /// <summary>
    ///  An Anadex: 2 on.
    /// </summary>
    Anadex = 3,

    /// <summary>
    ///  An Okidata: 3 and 4 on.
    /// </summary>
    Okidata = 4,

    /// <summary>
    ///  An Apple Dot Matrix Printer: 3 on.
    /// </summary>
    AppleDotMatrix = 5,

    /// <summary>
    ///  An Okidata 84 without Step II graphics: 4 on.
    /// </summary>
    Okidata84 = 6,

    /// <summary>
    ///  A letter quality printer, and the transparent mode, in which the firmware passes everything on: all off.
    /// </summary>
    Transparent = 7
}
