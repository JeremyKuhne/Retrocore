// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What is plugged into the Enhanced Graphics Adapter, which its four switches name for the BIOS.
/// </summary>
public enum EgaMonitor
{
    /// <summary>
    ///  IBM's Enhanced Color Display, the 5154: 200 lines of 16 colors, or 350 of 64.
    /// </summary>
    Enhanced,

    /// <summary>
    ///  IBM's Color Display, the 5153: 200 lines of 16 colors.
    /// </summary>
    Color,

    /// <summary>
    ///  IBM's Monochrome Display, the 5151: 350 lines.
    /// </summary>
    Monochrome
}
