// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  What a Macintosh file has besides its data fork, name, type and lock.
/// </summary>
/// <param name="FinderInfo">
///  The Finder's 16 bytes: the file's type and creator, flags, and its icon's place and window.
/// </param>
/// <param name="Resources">The resource fork.</param>
/// <param name="Created">
///  When it was made, in seconds since the start of 1904, or 0 for now, or for the date of the file that it replaces.
/// </param>
/// <param name="Modified">When it was last changed, in seconds since the start of 1904, or 0 for now.</param>
public sealed record MacFileAttributes(
    ReadOnlyMemory<byte> FinderInfo,
    ReadOnlyMemory<byte> Resources,
    uint Created = 0,
    uint Modified = 0);
