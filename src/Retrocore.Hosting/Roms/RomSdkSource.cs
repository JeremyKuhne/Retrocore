// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Retrocore's SDK as a place to look in: its ROMs are built from their sources when they are read.
/// </summary>
/// <param name="build">Builds a ROM from what its entry's <see cref="RomEntry.Sdk"/> names.</param>
/// <param name="isOwn">Whether the SDK is a launch's own copy, whose ROMs are used whatever their bytes.</param>
/// <param name="has">Whether the SDK has the sources of what an entry names, or null when it has all.</param>
internal sealed class RomSdkSource(Func<string, byte[]> build, bool isOwn = false, Func<string, bool>? has = null) : IRomSource
{
    /// <summary>
    ///  The name it is shown by.
    /// </summary>
    internal const string DisplayName = "Retrocore SDK";

    /// <inheritdoc/>
    public string Name => DisplayName;

    /// <inheritdoc/>
    public RomFound? Find(RomEntry rom) => rom.Sdk is { } sdk && has?.Invoke(sdk) != false
        ? new(DisplayName, Location: null, () => build(sdk)) { IsAnyBytes = isOwn }
        : null;
}
