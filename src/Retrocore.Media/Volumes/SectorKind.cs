// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What a volume says of one of its sectors, files aside.
/// </summary>
public enum SectorKind
{
    /// <summary>
    ///  Free for a file to take.
    /// </summary>
    Free,

    /// <summary>
    ///  In use, as any file's is.
    /// </summary>
    Used,

    /// <summary>
    ///  The volume's own: its directory, or its table of what is free.
    /// </summary>
    Directory,

    /// <summary>
    ///  What starts the system, or is kept for that.
    /// </summary>
    System,

    /// <summary>
    ///  Not one the file system has, though its place on the disk is.
    /// </summary>
    Outside,

    /// <summary>
    ///  One byte throughout, or nothing that reads, on a disk whose file system is not read (<see cref="RawDisk"/>).
    /// </summary>
    Blank,

    /// <summary>
    ///  With something written in it, on a disk whose file system is not read (<see cref="RawDisk"/>).
    /// </summary>
    Written
}
