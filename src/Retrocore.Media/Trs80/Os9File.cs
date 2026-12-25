// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file or directory of an OS-9 disk, or a deleted file whose descriptor is still there.
/// </summary>
/// <param name="Name">Its name.</param>
/// <param name="Path">
///  Its path from the root directory, with a number after it when an earlier one has the same.
/// </param>
/// <param name="Parent">The descriptor of the directory it is in.</param>
/// <param name="Entry">Its place among that directory's entries.</param>
/// <param name="Descriptor">The sector of its own descriptor.</param>
/// <param name="Attributes">Its attributes, as the descriptor has them.</param>
/// <param name="Length">Its length in bytes.</param>
/// <param name="Segments">The sectors it has, in order: where each run of them starts, and how many it has.</param>
/// <param name="Modified">When it was last changed, or null when the descriptor says nothing.</param>
/// <param name="Problem">Why it does not read whole, or null.</param>
internal sealed record Os9File(
    string Name,
    string Path,
    int Parent,
    int Entry,
    int Descriptor,
    byte Attributes,
    long Length,
    IReadOnlyList<(int Start, int Count)> Segments,
    DateTime? Modified,
    string? Problem)
{
    /// <summary>
    ///  Gets whether it is a directory.
    /// </summary>
    internal bool IsDirectory => (Attributes & Os9Disk.Directory) != 0;

    /// <summary>
    ///  Gets whether its owner may not write it.
    /// </summary>
    internal bool IsLocked => (Attributes & Os9Disk.OwnerWrites) == 0;
}
