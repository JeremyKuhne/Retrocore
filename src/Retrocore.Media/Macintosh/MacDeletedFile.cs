// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A deleted file of a Macintosh volume, as far as an old record of the catalog or the tags of its blocks still say.
/// </summary>
/// <param name="File">The file, or null when what is left isn't all of it.</param>
/// <param name="Directory">The path of the directory that it comes back to.</param>
/// <param name="Number">Its number.</param>
/// <param name="FinderInfo">What the Finder keeps about it: 16 bytes, the type and creator first.</param>
/// <param name="Created">When it was made, in the Macintosh's seconds, or 0 when nothing says.</param>
/// <param name="Modified">When it was last changed, in the Macintosh's seconds, or 0 when nothing says.</param>
/// <param name="Data">Its data fork.</param>
/// <param name="Resources">Its resource fork.</param>
/// <param name="Record">The catalog's record of it, or null when that isn't left.</param>
internal sealed record MacDeletedFile(
    DeletedFile? File,
    string Directory,
    uint Number,
    ReadOnlyMemory<byte> FinderInfo,
    uint Created,
    uint Modified,
    MacDeletedFork Data,
    MacDeletedFork Resources,
    byte[]? Record = null)
{
    /// <summary>
    ///  Gets the allocation blocks of both forks.
    /// </summary>
    public IReadOnlyList<int> Blocks { get; } = [.. Data.Blocks, .. Resources.Blocks];
}
