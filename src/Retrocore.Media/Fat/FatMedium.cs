// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Fat;

/// <summary>
///  What a volume with a file allocation table is on, which its boot sector does not say.
/// </summary>
internal enum FatMedium
{
    /// <summary>
    ///  A floppy disk, whose table's entries GEMDOS takes to have 12 bits.
    /// </summary>
    Floppy,

    /// <summary>
    ///  A partition of an Atari hard disk, whose driver gives GEMDOS a table of 16-bit entries.
    /// </summary>
    Partition,

    /// <summary>
    ///  Something else, where the number of clusters decides, as on MS-DOS.
    /// </summary>
    Other
}
