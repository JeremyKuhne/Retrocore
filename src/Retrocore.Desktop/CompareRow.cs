// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A file of two images that are compared, or sectors of theirs that are of no file.
/// </summary>
/// <param name="Name">What sectors are of, or null for a file.</param>
/// <param name="First">The file on the image compared against, or null.</param>
/// <param name="Second">The file on the other, or null.</param>
/// <param name="Says">How they differ, in a few words, or <c>same</c>.</param>
/// <param name="Differs">Whether they do.</param>
/// <param name="Read">Reads the bytes of both.</param>
internal sealed record CompareRow(string? Name, MediaFile? First, MediaFile? Second, string Says, bool Differs, Func<IReadOnlyList<CompareBlock>> Read)
{
    /// <summary>
    ///  Gets all that differs, or null.
    /// </summary>
    internal string? Tip { get; init; }

    /// <summary>
    ///  Gets the volumes that the files are on, or null for sectors.
    /// </summary>
    internal (IMediaVolume First, IMediaVolume Second)? Volumes { get; init; }
}
