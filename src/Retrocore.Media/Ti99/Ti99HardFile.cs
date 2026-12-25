// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Ti99;

/// <summary>
///  A file of a TI-99/4A's hard disk.
/// </summary>
/// <param name="Unit">The allocation unit of its first descriptor record.</param>
/// <param name="Record">That record.</param>
/// <param name="Records">The units of all of its records, the first one's first. Two can be in one unit.</param>
/// <param name="RecordSectors">The sectors of its records, up to one that is not a record.</param>
/// <param name="Data">The units of its contents, in the file's order.</param>
/// <param name="Problem">What is wrong with it, or null.</param>
internal sealed record Ti99HardFile(
    int Unit,
    Ti99File Record,
    IReadOnlyList<int> Records,
    IReadOnlyList<int> RecordSectors,
    IReadOnlyList<int> Data,
    string? Problem);
