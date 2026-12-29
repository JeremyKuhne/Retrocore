// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A file in a library's index.
/// </summary>
/// <param name="Length">Its length when it was indexed.</param>
/// <param name="Written">When it was last written then, in UTC.</param>
/// <param name="Sha256">Its SHA-256, or null when it was not read.</param>
/// <param name="Metadata">What it says of itself (<see cref="ImageMetadata"/>), empty when it was not read.</param>
/// <param name="InCloud">Whether its bytes were in the cloud only, so it was not read.</param>
internal sealed record IndexedImage(long Length, DateTime Written, string? Sha256, JsonObject Metadata, bool InCloud)
{
    /// <summary>
    ///  Gets the hash of its disk's sectors (<see cref="Media.Volumes.SectorHash"/>), or null when it was not read or has none.
    /// </summary>
    internal string? SectorsSha256 { get; init; }
}
