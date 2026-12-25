// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Acorn;

/// <summary>
///  A block of a file as the BBC Micro's cassette filing system recorded it.
/// </summary>
/// <param name="Start">The half-cycle that its synchronisation byte starts at.</param>
/// <param name="End">The half-cycle after its last byte.</param>
/// <param name="Baud">Its rate.</param>
/// <param name="Name">Its file's name, as bytes.</param>
/// <param name="LoadAddress">Where the file loads.</param>
/// <param name="ExecutionAddress">Where the file starts.</param>
/// <param name="Number">Its number in the file, from 0.</param>
/// <param name="Flag">Its flag: bit 0 for a locked file, bit 7 for the file's last block.</param>
/// <param name="Data">Its bytes, with zeros for those that the tape lacks.</param>
/// <param name="IsWhole">Whether its bytes add up to their check.</param>
internal sealed record AcornTapeBlock(
    int Start,
    int End,
    int Baud,
    byte[] Name,
    uint LoadAddress,
    uint ExecutionAddress,
    int Number,
    byte Flag,
    byte[] Data,
    bool IsWhole)
{
    /// <summary>
    ///  Gets whether the file is locked.
    /// </summary>
    internal bool IsLocked => (Flag & 0x01) != 0;

    /// <summary>
    ///  Gets whether it is its file's last.
    /// </summary>
    internal bool IsLast => (Flag & 0x80) != 0;
}
