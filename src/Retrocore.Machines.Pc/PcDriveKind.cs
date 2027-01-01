// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A diskette drive of an IBM PC or PC XT.
/// </summary>
public enum PcDriveKind
{
    /// <summary>
    ///  The 5¼-inch drive of 40 tracks, 360 KB.
    /// </summary>
    Inch525,

    /// <summary>
    ///  The 3½-inch drive of 80 tracks, 720 KB, which the PC XT's BIOS of 1986 knows.
    /// </summary>
    Inch35
}
