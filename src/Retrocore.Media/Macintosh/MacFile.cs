// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A file on a Macintosh volume, as its directory has it.
/// </summary>
/// <param name="Name">The name.</param>
/// <param name="NameCodes">The name's characters, in the Macintosh's codes.</param>
/// <param name="FinderInfo">The Finder's 16 bytes: its type, creator and flags, and its icon's place.</param>
/// <param name="Locked">Whether it is locked.</param>
/// <param name="Created">When it was made, in seconds since the start of 1904.</param>
/// <param name="Modified">When it was last changed, in seconds since the start of 1904.</param>
/// <param name="Data">The data fork.</param>
/// <param name="Resources">The resource fork.</param>
internal sealed record MacFile(
    string Name,
    ReadOnlyMemory<byte> NameCodes,
    ReadOnlyMemory<byte> FinderInfo,
    bool Locked,
    uint Created,
    uint Modified,
    MacFork Data,
    MacFork Resources);
