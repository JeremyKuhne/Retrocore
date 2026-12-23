// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Alto;

/// <summary>
///  A file as the main directory enters it.
/// </summary>
/// <param name="Name">Its name, without the period that ends every name.</param>
/// <param name="Id">Its identifier.</param>
/// <param name="Leader">Its leader page.</param>
/// <param name="Place">Its entry's place in the directory, in words.</param>
internal sealed record AltoFile(string Name, AltoFileId Id, int Leader, int Place)
{
    /// <summary>
    ///  Gets the file's pages, the leader page first, as far as they follow.
    /// </summary>
    internal IReadOnlyList<int> Pages { get; init; } = [];

    /// <summary>
    ///  Gets when the file was last written, in Greenwich's time, or null when its leader page does not read or has
    ///  no date.
    /// </summary>
    internal DateTime? Written { get; init; }

    /// <summary>
    ///  Gets the file's length in bytes, as far as its pages follow.
    /// </summary>
    internal int Length { get; init; }

    /// <summary>
    ///  Gets what is wrong with the file, so that it does not read, or null.
    /// </summary>
    internal string? Problem { get; init; }
}
