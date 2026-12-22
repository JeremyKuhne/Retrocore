// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  What an <see cref="AtariFlashChip"/> is doing.
/// </summary>
internal enum AtariFlashState
{
    /// <summary>
    ///  Reading its contents or its identification, and taking commands.
    /// </summary>
    Reading,

    /// <summary>
    ///  Waiting for the byte to store, the next write.
    /// </summary>
    ProgramReady,

    /// <summary>
    ///  Storing a byte.
    /// </summary>
    Programming,

    /// <summary>
    ///  Trying to store a byte that needs an erase first, until its time limit and then until a reset.
    /// </summary>
    Failing,

    /// <summary>
    ///  Waiting for more sectors to erase.
    /// </summary>
    EraseWindow,

    /// <summary>
    ///  Erasing.
    /// </summary>
    Erasing
}
