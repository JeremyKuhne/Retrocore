// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The memory each disk drive's own 6507 runs from, as its view reports areas. An area for each drive keeps its
///  firmware's debug information apart from the computer's code, and the other drives', at the same addresses.
/// </summary>
internal enum AtariDriveArea
{
    /// <summary>
    ///  Drive 1's.
    /// </summary>
    Drive1 = 1,

    /// <summary>
    ///  Drive 2's.
    /// </summary>
    Drive2,

    /// <summary>
    ///  Drive 3's.
    /// </summary>
    Drive3,

    /// <summary>
    ///  Drive 4's.
    /// </summary>
    Drive4
}
