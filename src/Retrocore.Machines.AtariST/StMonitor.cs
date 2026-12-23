// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The monitor on the video port, which the machine detects.
/// </summary>
public enum StMonitor
{
    /// <summary>
    ///  A color monitor, such as the SC1224: 320 by 200 or 640 by 200 pixels, inside a border.
    /// </summary>
    Color,

    /// <summary>
    ///  The SM124 monochrome monitor: 640 by 400 pixels.
    /// </summary>
    Monochrome
}
