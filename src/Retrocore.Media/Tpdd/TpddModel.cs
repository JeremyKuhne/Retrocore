// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Tpdd;

/// <summary>
///  A Tandy Portable Disk Drive.
/// </summary>
public enum TpddModel
{
    /// <summary>
    ///  The Portable Disk Drive (26-3808): 100 KB disks of 80 sectors, one directory of 40 files, and an
    ///  FDC-emulation mode for sector access.
    /// </summary>
    Tpdd1,

    /// <summary>
    ///  The Portable Disk Drive 2 (26-3814): 200 KB disks of 160 sectors as two banks, each with a directory of 40
    ///  files, and sector access through a sector buffer.
    /// </summary>
    Tpdd2
}
