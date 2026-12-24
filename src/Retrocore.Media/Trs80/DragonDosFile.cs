// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file as a DragonDOS disk's directory has it.
/// </summary>
/// <param name="Name">Its name.</param>
/// <param name="Extension">Its extension, or empty.</param>
/// <param name="IsProtected">Whether it is protected from writing and deleting.</param>
/// <param name="Entries">
///  The numbers of its directory entries: its first, and those that go on with its extents.
/// </param>
/// <param name="Extents">Its sectors: where each run starts on the disk, and how many it has.</param>
/// <param name="LastBytes">The bytes that it has of its last sector, 0 for all.</param>
/// <param name="Problem">What is wrong with its entries, or null.</param>
internal sealed record DragonDosFile(
    string Name,
    string Extension,
    bool IsProtected,
    IReadOnlyList<int> Entries,
    IReadOnlyList<(int Start, int Count)> Extents,
    int LastBytes,
    string? Problem)
{
    /// <summary>
    ///  Gets the name as the directory command shows it, with a dot before an extension.
    /// </summary>
    internal string Shown => Extension.Length == 0 ? Name : $"{Name}.{Extension}";

    /// <summary>
    ///  Gets whether its last entry has no room for more extents.
    /// </summary>
    internal bool IsFull => Extents.Count == 4 + (7 * (Entries.Count - 1));

    /// <summary>
    ///  Gets how many sectors it has.
    /// </summary>
    internal int SectorCount => Extents.Sum(extent => extent.Count);

    /// <summary>
    ///  Gets its length in bytes.
    /// </summary>
    internal int Length => SectorCount == 0 ? 0 : (SectorCount * DragonDosDisk.SectorSize) - (LastBytes == 0 ? 0 : DragonDosDisk.SectorSize - LastBytes);

    /// <summary>
    ///  Gets its sectors.
    /// </summary>
    /// <returns>Their places on the disk, in the file's order.</returns>
    internal IEnumerable<int> Sectors() => Extents.SelectMany(extent => Enumerable.Range(extent.Start, extent.Count));
}
