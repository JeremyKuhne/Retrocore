// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A file to put on a Macintosh volume.
/// </summary>
/// <param name="Name">The name, in the Macintosh's codes.</param>
/// <param name="FinderInfo">The Finder's 16 bytes.</param>
/// <param name="Locked">Whether it is locked.</param>
/// <param name="Created">When it was made, in seconds since the start of 1904.</param>
/// <param name="Modified">When it was last changed, in seconds since the start of 1904.</param>
/// <param name="Data">The data fork.</param>
/// <param name="Resources">The resource fork.</param>
internal sealed record MacFileContents(
    byte[] Name,
    byte[] FinderInfo,
    bool Locked,
    uint Created,
    uint Modified,
    byte[] Data,
    byte[] Resources);
