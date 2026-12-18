// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  What backs an address the emulator's instructions reach.
/// </summary>
public enum AltoMemoryArea
{
    /// <summary>
    ///  Main memory, in the emulator's normal bank.
    /// </summary>
    Ram,

    /// <summary>
    ///  The I/O page, 177000B-177777B: device registers, and the memory's own.
    /// </summary>
    Io,
}
