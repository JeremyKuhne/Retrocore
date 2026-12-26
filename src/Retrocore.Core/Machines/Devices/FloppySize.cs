// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The size of a floppy disk.
/// </summary>
public enum FloppySize : byte
{
    /// <summary>
    ///  Not a floppy disk.
    /// </summary>
    None,

    /// <summary>
    ///  A 3½-inch disk.
    /// </summary>
    Inch35,

    /// <summary>
    ///  A 5¼-inch disk.
    /// </summary>
    Inch525,

    /// <summary>
    ///  An 8-inch disk.
    /// </summary>
    Inch8,

    /// <summary>
    ///  A 3-inch disk, in a hard case.
    /// </summary>
    Inch3
}
