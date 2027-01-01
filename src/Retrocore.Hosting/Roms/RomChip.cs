// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What is in one socket of a machine's hardware.
/// </summary>
/// <param name="Socket">The socket.</param>
/// <param name="Rom">The known ROM in it, or null for an empty socket or a file that isn't a known ROM.</param>
/// <param name="Found">Where its bytes are, or null when it is missing or empty.</param>
/// <param name="IsOverride">Whether the machine chose it in place of its set's.</param>
/// <param name="File">The file the machine chose, when it chose one rather than a known ROM, or null.</param>
/// <param name="Live">What an SDK folder builds for it from its sources as they are, or null.</param>
/// <param name="Problem">Why that isn't there, or null.</param>
internal sealed record RomChip(
    RomSocket Socket,
    RomEntry? Rom,
    RomFound? Found,
    bool IsOverride,
    string? File,
    RomTarget? Live = null,
    string? Problem = null)
{
    /// <summary>
    ///  Gets whether the socket has a ROM that no place has, or a file that is gone.
    /// </summary>
    internal bool IsMissing => Found is null && (Rom is not null || File is not null || !Socket.IsOptional);

    /// <summary>
    ///  Gets the chip's name: its ROM's id or its file's name, or null for none.
    /// </summary>
    internal string? Name => Rom?.Id ?? Live?.DisplayName ?? Path.GetFileName(File);
}
