// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  How a color monitor or television shows the CoCo's composite video.
/// </summary>
public enum CocoMonitor : byte
{
    /// <summary>
    ///  Each dot in its own color, but for the modes whose dots make artifact colors, which are looked up a dot or a
    ///  pair at a time (<see cref="CocoArtifactColors"/>).
    /// </summary>
    Color,

    /// <summary>
    ///  A monitor that tells fine detail from color, as later sets' adaptive filters do: patterns of dots that go on for
    ///  a few cycles of the color subcarrier are solid colors, and all else is sharp.
    /// </summary>
    Composite,

    /// <summary>
    ///  A color television of the time, which takes all fine detail for color, so text has colored fringes too.
    /// </summary>
    Television
}
