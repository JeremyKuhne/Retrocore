// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Fat;

/// <summary>
///  An entry of a directory on a volume with a file allocation table.
/// </summary>
/// <param name="Name">The name, with its extension after a period, without the spaces that pad them.</param>
/// <param name="Attributes">Its attributes.</param>
/// <param name="Cluster">Its first cluster, or 0 when it has none.</param>
/// <param name="Length">Its length in bytes, 0 for a directory.</param>
/// <param name="Modified">When it was last changed, or null when it does not say.</param>
/// <param name="Offset">Where the entry is in the volume, in bytes.</param>
internal sealed record FatEntry(
    string Name,
    FatAttributes Attributes,
    int Cluster,
    long Length,
    DateTime? Modified,
    int Offset)
{
    /// <summary>
    ///  Gets whether it is a directory.
    /// </summary>
    internal bool IsDirectory => (Attributes & FatAttributes.Directory) != 0;

    /// <summary>
    ///  Gets whether it can't be changed.
    /// </summary>
    internal bool IsLocked => (Attributes & FatAttributes.ReadOnly) != 0;
}
