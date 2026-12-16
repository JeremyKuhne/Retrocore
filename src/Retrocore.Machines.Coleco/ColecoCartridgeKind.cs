// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A ColecoVision cartridge's board: how its ROM reaches <c>$8000</c>-<c>$FFFF</c>.
/// </summary>
public enum ColecoCartridgeKind
{
    /// <summary>
    ///  Up to 32K of ROM, without bank switching.
    /// </summary>
    Standard,

    /// <summary>
    ///  The MegaCart: 16K banks, the last at <c>$8000</c>-<c>$BFFF</c> and the selected one at <c>$C000</c>-<c>$FFFF</c>,
    ///  selected by reading <c>$FFC0</c>-<c>$FFFF</c>.
    /// </summary>
    MegaCart,

    /// <summary>
    ///  The X-in-1 multicart: 32K games, the last at power-on, selected by reading <c>$FFC0</c>-<c>$FFFF</c>.
    /// </summary>
    XIn1
}
