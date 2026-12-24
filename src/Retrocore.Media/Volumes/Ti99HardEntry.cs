// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Ti99;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file or a directory of a <see cref="Ti99HardVolume"/>, as it is listed.
/// </summary>
/// <param name="Name">Its name.</param>
/// <param name="Path">Its path, which no other has.</param>
/// <param name="Holder">The directory that it is in.</param>
/// <param name="File">The file, or null for a directory.</param>
/// <param name="Folder">The directory, or null for a file.</param>
internal sealed record Ti99HardEntry(string Name, string Path, Ti99HardFolder Holder, Ti99HardFile? File, Ti99HardFolder? Folder)
{
    /// <summary>
    ///  Gets what is wrong with it, or null.
    /// </summary>
    internal string? Problem => File is { } file ? file.Problem : Folder?.Problem;

    /// <summary>
    ///  Gets the allocation unit of its record.
    /// </summary>
    internal int Unit => File?.Unit ?? Folder?.Unit ?? 0;

    /// <summary>
    ///  Gets the allocation units that it has. A directory that does not read is known to have only its record's.
    /// </summary>
    internal IReadOnlyList<int> Units { get; } = File is { } file
        ? [.. file.Records, .. file.Data]
        : Folder is not { } folder ? [] : folder.Problem is null ? [folder.Unit, folder.IndexUnit] : [folder.Unit];
}
