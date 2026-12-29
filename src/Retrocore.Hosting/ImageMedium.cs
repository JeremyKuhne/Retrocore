// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What an image is an image of.
/// </summary>
internal enum ImageMedium
{
    /// <summary>
    ///  It can't be told, or it is a program or another file.
    /// </summary>
    Unknown,

    /// <summary>
    ///  A 5¼-inch disk.
    /// </summary>
    Disk525,

    /// <summary>
    ///  A 3½-inch disk, or a 3-inch one.
    /// </summary>
    Disk35,

    /// <summary>
    ///  An 8-inch disk.
    /// </summary>
    Disk8,

    /// <summary>
    ///  A tape or data pack.
    /// </summary>
    Tape,

    /// <summary>
    ///  A cartridge.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  A hard disk.
    /// </summary>
    HardDisk
}
