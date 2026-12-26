// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What is plugged into the color/graphics adapter, the PCjr or the Tandy 1000.
/// </summary>
public enum CgaMonitor
{
    /// <summary>
    ///  An RGB monitor, such as IBM's 5153, on the direct drive output.
    /// </summary>
    Rgb,

    /// <summary>
    ///  A composite color monitor that tells fine detail from color: only patterns of dots that go on for three cycles
    ///  of the color subcarrier turn into colors, and none do in the text modes.
    /// </summary>
    Composite,

    /// <summary>
    ///  A color television of the time, or a monitor that decodes as one: all fine detail turns into color.
    /// </summary>
    Television
}
