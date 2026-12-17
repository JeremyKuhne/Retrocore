// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The values of a microinstruction's BS field (<i>Alto Hardware Manual</i>, May 1979, section 2.1 and appendix A).
/// </summary>
public static class AltoBusSource
{
    /// <summary>
    ///  <c>&lt;-RName</c>: the R register RSELECT names.
    /// </summary>
    public const int ReadR = 0;

    /// <summary>
    ///  <c>RName&lt;-</c>: load the R register from the shifter's output; the bus is 0.
    /// </summary>
    public const int LoadR = 1;

    /// <summary>
    ///  No source: the bus is all ones.
    /// </summary>
    public const int None = 2;

    /// <summary>
    ///  Task-specific (3): in a RAM-related task, <c>&lt;-SLOCATION</c>, the S register RSELECT names (M for 0).
    /// </summary>
    public const int TaskSpecific3 = 3;

    /// <summary>
    ///  Task-specific (4): in a RAM-related task, <c>SLOCATION&lt;-</c>, load that S register from M.
    /// </summary>
    public const int TaskSpecific4 = 4;

    /// <summary>
    ///  <c>&lt;-MD</c>: memory data.
    /// </summary>
    public const int ReadMemoryData = 5;

    /// <summary>
    ///  <c>&lt;-MOUSE</c>: the mouse's four bits in bits 12-15, ones above.
    /// </summary>
    public const int ReadMouse = 6;

    /// <summary>
    ///  <c>&lt;-DISP</c>: IR's displacement, bits 8-15, sign extended when IR's index field is nonzero.
    /// </summary>
    public const int ReadDisplacement = 7;
}
