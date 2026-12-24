// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Which of Epson's FX printers a <see cref="FxPrinter"/> is.
/// </summary>
public enum FxPrinterModel
{
    /// <summary>
    ///  The FX-80 of 1983.
    /// </summary>
    Fx80,

    /// <summary>
    ///  The JX-80 of 1984, an FX-80 with a ribbon of four colors.
    /// </summary>
    Jx80,

    /// <summary>
    ///  The FX-850 of 1988, with two faces of near letter quality.
    /// </summary>
    Fx850
}
