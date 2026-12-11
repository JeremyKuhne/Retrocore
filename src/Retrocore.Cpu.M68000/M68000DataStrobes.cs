// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The 68000's data strobes, which say which halves of the 16-bit data bus a cycle uses.
/// </summary>
/// <remarks>
///  <para>
///   The 68000 has no A0: a word access drives both strobes at an even address, and a byte access drives UDS for the
///   even byte (D8-D15) or LDS for the odd byte (D0-D7).
///  </para>
/// </remarks>
[Flags]
public enum M68000DataStrobes : byte
{
    /// <summary>
    ///  No strobe.
    /// </summary>
    None = 0,

    /// <summary>
    ///  LDS: the odd byte, on D0-D7.
    /// </summary>
    Lower = 1,

    /// <summary>
    ///  UDS: the even byte, on D8-D15.
    /// </summary>
    Upper = 2,

    /// <summary>
    ///  UDS and LDS: the whole word.
    /// </summary>
    Word = Lower | Upper
}
