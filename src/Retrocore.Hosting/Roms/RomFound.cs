// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Where a ROM was found.
/// </summary>
/// <param name="Source">The name of the place, such as a folder's path.</param>
/// <param name="Location">The file, or null when it is built rather than read.</param>
/// <param name="Read">Reads or builds its bytes, in the chip's own order.</param>
internal sealed record RomFound(string Source, string? Location, Func<byte[]> Read)
{
    /// <summary>
    ///  Gets the full path of the file it is in, a .zip for one in there, or null for a built one.
    /// </summary>
    internal string? File { get; init; }

    /// <summary>
    ///  Gets the assemblies of the SDK folder's sources it was built from, or none for a file or Retrocore's own SDK.
    /// </summary>
    internal IReadOnlyList<AssemblyResult> Sources { get; init; } = [];

    /// <summary>
    ///  Gets the address of the chip's first byte in <see cref="Sources"/>.
    /// </summary>
    internal int Address { get; init; }

    /// <summary>
    ///  Gets whether it is used whatever its bytes are, as what a launch's own copy of the SDK builds is.
    /// </summary>
    internal bool IsAnyBytes { get; init; }

    /// <summary>
    ///  Gets how it is made, when that isn't by reading a file or building the place's sources.
    /// </summary>
    internal string? Note { get; init; }
}
