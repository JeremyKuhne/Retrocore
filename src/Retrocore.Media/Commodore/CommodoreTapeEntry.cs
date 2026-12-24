// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  A file as a tape's pulses have it.
/// </summary>
/// <param name="Header">Its header's bytes: its type, addresses and name, and what a program put after them.</param>
/// <param name="IsHeaderWhole">Whether every byte of its header read.</param>
/// <param name="Start">The pulse that its header's leader starts at.</param>
/// <param name="HeaderEnd">The pulse after its header's trailer.</param>
/// <param name="End">The pulse after its last block.</param>
/// <param name="Contents">
///  A program's address and bytes, or a data file's bytes, as a disk has them; or null when there are none.
/// </param>
/// <param name="Problem">What is wrong with it, or null.</param>
internal sealed record CommodoreTapeEntry(
    byte[] Header,
    bool IsHeaderWhole,
    int Start,
    int HeaderEnd,
    int End,
    byte[]? Contents,
    string? Problem)
{
    /// <summary>
    ///  Gets whether it is a data file, not a program.
    /// </summary>
    internal bool IsData => Header[0] == CommodoreTapeReader.DataHeader;
}
