// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  The attributes to give an injected file; unspecified values use the filesystem's default or preserve an existing
///  file's attributes when replacing it.
/// </summary>
/// <param name="Type">A filesystem-specific type, such as <c>PRG</c>, <c>SEQ</c>, <c>BIN</c> or <c>$06</c>.</param>
/// <param name="Address">A load address or ProDOS auxiliary type.</param>
/// <param name="ExecutionAddress">A DFS execution address.</param>
/// <param name="Locked">Whether to lock the file, when the filesystem supports it.</param>
/// <param name="Macintosh">
///  The rest of a Macintosh file, which a Macintosh volume takes, and a ProDOS one as an extended file. Its type and
///  creator give way to <paramref name="Type"/>.
/// </param>
public sealed record MediaFileOptions(
    string? Type = null,
    long? Address = null,
    long? ExecutionAddress = null,
    bool Locked = false,
    MacFileAttributes? Macintosh = null);
