// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Which of Texas Instruments' video display processors a <see cref="Tms9918"/> is.
/// </summary>
public enum Tms9918Model
{
    /// <summary>
    ///  The TMS9918: a 9918A without Graphics II, whose mode bit M3 does nothing. The TI-99/4's.
    /// </summary>
    Tms9918,

    /// <summary>
    ///  The TMS9918A: 60 Hz, 262 lines, composite video out. The TI-99/4A's and the MSX's.
    /// </summary>
    Tms9918A,

    /// <summary>
    ///  The TMS9928A: the 9918A with Y, R-Y and B-Y outputs. The ColecoVision's and the Adam's.
    /// </summary>
    Tms9928A,

    /// <summary>
    ///  The TMS9929A: the 9928A's outputs at 50 Hz, 313 lines. PAL ColecoVisions', TI-99/4As' and MSXs'.
    /// </summary>
    Tms9929A
}
