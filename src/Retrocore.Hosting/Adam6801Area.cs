// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Which of the Adam's 6801s a memory is: each one's address space is its own, and its firmware's module names it.
/// </summary>
internal enum Adam6801Area
{
    /// <summary>
    ///  The ADAMnet master's, on the main board.
    /// </summary>
    Master,

    /// <summary>
    ///  The keyboard's.
    /// </summary>
    Keyboard,

    /// <summary>
    ///  The printer's.
    /// </summary>
    Printer,

    /// <summary>
    ///  The Digital Data Pack drive's.
    /// </summary>
    DataPack,

    /// <summary>
    ///  The first disk drive's.
    /// </summary>
    Disk1,

    /// <summary>
    ///  The second disk drive's.
    /// </summary>
    Disk2
}
