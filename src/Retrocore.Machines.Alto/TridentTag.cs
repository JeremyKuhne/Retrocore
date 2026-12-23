// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  What a Trident control word's number is for ("Disk Control Output", sheet 16 of drawing 216468).
/// </summary>
internal enum TridentTag
{
    /// <summary>
    ///  Nothing.
    /// </summary>
    None,

    /// <summary>
    ///  The drive to select.
    /// </summary>
    Drive,

    /// <summary>
    ///  The cylinder to seek.
    /// </summary>
    Cylinder,

    /// <summary>
    ///  The head to select.
    /// </summary>
    Head,

    /// <summary>
    ///  The control lines: read, write and the rest of a command block's read and write command.
    /// </summary>
    Control
}
