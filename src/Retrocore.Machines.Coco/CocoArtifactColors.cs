// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  How a composite monitor colors the CoCo 1 and 2's 256-dot two-color graphics (PMODE 4 in color set 1): each
///  pair of dots, one lit and one dark, shows red or blue, and which is which depends on the phase the VDG's clock
///  started in.
/// </summary>
/// <remarks>
///  <para>
///   On the CoCo 3, the order with <c>$FF98</c>'s burst phase bit clear, in the compatible mode's 256-dot and the
///   GIME's 256 and 320-dot two-color graphics; the bit swaps it. In the GIME's 512 and 640-dot two and four-color
///   graphics it orders the same way: two lit dots then two dark, starting a multiple of four dots into the 640,
///   show as lit then dark does at 256 dots.
///  </para>
/// </remarks>
public enum CocoArtifactColors : byte
{
    /// <summary>
    ///  Lit then dark is blue, dark then lit red.
    /// </summary>
    BlueRed,

    /// <summary>
    ///  Lit then dark is red, dark then lit blue.
    /// </summary>
    RedBlue,

    /// <summary>
    ///  None, as an RGB monitor or a sharp display shows the dots.
    /// </summary>
    None
}
