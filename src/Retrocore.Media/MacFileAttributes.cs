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
/// <param name="ExtendedFinderInfo">
///  The Finder's second 16 bytes, which only a ProDOS volume's extended files keep here, or none.
/// </param>
/// <param name="ProDosType">
///  The ProDOS type and auxiliary type of a file from a ProDOS volume, whose type and creator can be a Macintosh
///  program's own, or null.
/// </param>
public sealed record MacFileAttributes(
    ReadOnlyMemory<byte> FinderInfo,
    ReadOnlyMemory<byte> Resources,
    uint Created = 0,
    uint Modified = 0,
    ReadOnlyMemory<byte> ExtendedFinderInfo = default,
    (int Type, int Aux)? ProDosType = null);
