// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  What happens in a character of the 6845's.
/// </summary>
[Flags]
internal enum CpcBeamEvents
{
    /// <summary>
    ///  Nothing that the gate array counts.
    /// </summary>
    None = 0,

    /// <summary>
    ///  A horizontal sync ends, which counts a line.
    /// </summary>
    LineEnd = 1,

    /// <summary>
    ///  The 6845's vertical sync starts.
    /// </summary>
    VerticalSync = 2,

    /// <summary>
    ///  The gate array takes the new mode.
    /// </summary>
    Mode = 4,

    /// <summary>
    ///  The monitor starts a frame.
    /// </summary>
    Frame = 8
}
