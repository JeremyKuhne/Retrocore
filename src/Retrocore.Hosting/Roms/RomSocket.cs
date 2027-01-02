// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A place for one ROM chip on a piece of hardware's board.
/// </summary>
/// <param name="Id">Its id on the board, such as <c>ef</c>.</param>
/// <param name="Name">Its name, such as <c>EF</c>.</param>
/// <param name="Size">The size of the chip it takes, in bytes.</param>
/// <param name="Address">The address its first byte is at, or 0 when no processor reads it.</param>
/// <param name="IsLogic">Whether its chip is wired as logic rather than read by a processor.</param>
/// <param name="IsOptional">Whether the hardware works with it empty.</param>
/// <param name="Description">What its chip is for, or null.</param>
/// <param name="Every">
///  How far apart the addresses of two of its bytes in a row are: 1, or 2 for a chip with every other byte, and -1 for one
///  whose bytes are backwards.
/// </param>
/// <param name="Upper">
///  The address its second half's first byte is at, for a chip that is in two places, or null when it goes on from the first.
/// </param>
internal sealed record RomSocket(
    string Id,
    string Name,
    int Size,
    int Address,
    bool IsLogic,
    bool IsOptional,
    string? Description,
    int Every = 1,
    int? Upper = null);
