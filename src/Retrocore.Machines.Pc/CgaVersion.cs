// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A version of the color/graphics adapter. They differ in how bright the composite output makes the colors.
/// </summary>
public enum CgaVersion
{
    /// <summary>
    ///  The one of the PC's technical reference of April 1983: the six hues are equally bright, and in black and white
    ///  only the intensity tells colors apart.
    /// </summary>
    Old,

    /// <summary>
    ///  The one of the Options and Adapters reference of April 1984: red, green and blue each add a brightness of
    ///  their own, so that a monochrome monitor tells all 16 colors apart.
    /// </summary>
    New
}
