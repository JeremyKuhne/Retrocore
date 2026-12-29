// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A file's entry in a DOS disk's catalog.
/// </summary>
/// <param name="Place">Where the entry is, in bytes from the start of the disk's sectors.</param>
/// <param name="Name">The name as <c>CATALOG</c> shows it, without its padding.</param>
/// <param name="Type">The type.</param>
/// <param name="Locked">Whether the file is locked.</param>
/// <param name="Track">The first track/sector list's track.</param>
/// <param name="Sector">The first track/sector list's sector.</param>
/// <param name="Sectors">The sectors the file uses, its track/sector lists included, as the catalog has them.</param>
internal sealed record DosCatalogEntry(int Place, string Name, DosFileType Type, bool Locked, int Track, int Sector, int Sectors)
{
    /// <summary>
    ///  Gets the characters of the name that <c>CATALOG</c> shows in inverse or flashing, the first in bit 0.
    /// </summary>
    internal uint Inverse { get; init; }
}
