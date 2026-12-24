// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Ti99;

/// <summary>
///  A directory of a TI-99/4A's hard disk, as its record and its index have it.
/// </summary>
/// <param name="Unit">The allocation unit of its record, 0 for the root.</param>
/// <param name="IndexUnit">The allocation unit of its index of files.</param>
/// <param name="Name">Its name, which for the root is the volume's.</param>
/// <param name="Files">The units of its files' descriptor records, in the index's order.</param>
/// <param name="Folders">The units of its directories' records, in the order that it has them.</param>
/// <param name="Problem">What is wrong with its record or its index, or null.</param>
internal sealed record Ti99HardFolder(
    int Unit,
    int IndexUnit,
    string Name,
    IReadOnlyList<int> Files,
    IReadOnlyList<int> Folders,
    string? Problem);
