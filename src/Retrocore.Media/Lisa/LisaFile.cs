// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Lisa;

/// <summary>
///  A file or catalog of a Lisa disk, or a deleted file whose hint page is still there.
/// </summary>
/// <param name="Name">Its name.</param>
/// <param name="Path">Its path from the root catalog.</param>
/// <param name="Entry">Its place in the tree of names, or -1 for a deleted file.</param>
/// <param name="Parent">The number of the catalog it is in.</param>
/// <param name="Number">Its own number, as a file or as a catalog.</param>
/// <param name="IsCatalog">Whether it is a catalog, which holds other files.</param>
/// <param name="Hint">The page that says where the file is, or 0 when it has none that reads.</param>
/// <param name="Length">Its length in bytes.</param>
/// <param name="Runs">The pages it has, in order: where each run of them starts, and how many it has.</param>
/// <param name="IsLocked">Whether its safety switch is on, which keeps it from being deleted.</param>
/// <param name="Modified">When it was last changed, or null when the catalog says nothing.</param>
/// <param name="Problem">Why it does not read whole, or null.</param>
internal sealed record LisaFile(
    string Name,
    string Path,
    int Entry,
    int Parent,
    int Number,
    bool IsCatalog,
    int Hint,
    long Length,
    IReadOnlyList<(int Start, int Count)> Runs,
    bool IsLocked,
    DateTime? Modified,
    string? Problem);
