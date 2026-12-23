// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Fat;

/// <summary>
///  A directory entry's attributes, its byte 11.
/// </summary>
[Flags]
internal enum FatAttributes : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  The file can't be written or deleted.
    /// </summary>
    ReadOnly = 0x01,

    /// <summary>
    ///  A search for files leaves it out.
    /// </summary>
    Hidden = 0x02,

    /// <summary>
    ///  It is the system's.
    /// </summary>
    System = 0x04,

    /// <summary>
    ///  The entry is no file's: its name is the volume's.
    /// </summary>
    Label = 0x08,

    /// <summary>
    ///  It is a directory.
    /// </summary>
    Directory = 0x10,

    /// <summary>
    ///  It has been written since a backup last cleared this.
    /// </summary>
    Changed = 0x20,

    /// <summary>
    ///  What an entry with part of a long name has, which GEMDOS and MS-DOS don't have, and which others leave.
    /// </summary>
    LongName = ReadOnly | Hidden | System | Label
}
