// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Alto;

/// <summary>
///  The three words that tell an Alto file's pages from every other file's.
/// </summary>
/// <param name="SerialHigh">The serial number's high word, whose first bit marks a directory.</param>
/// <param name="SerialLow">The serial number's low word.</param>
/// <param name="Version">The version, 1 on every file.</param>
internal readonly record struct AltoFileId(ushort SerialHigh, ushort SerialLow, ushort Version)
{
    /// <summary>
    ///  The bit of <see cref="SerialHigh"/> that marks a directory.
    /// </summary>
    internal const ushort DirectoryBit = 0x8000;

    /// <summary>
    ///  Gets the identifier on every page that no file has: all ones.
    /// </summary>
    internal static AltoFileId Free { get; } = new(0xFFFF, 0xFFFF, 0xFFFF);

    /// <summary>
    ///  Gets the main directory's identifier, SysDir's.
    /// </summary>
    internal static AltoFileId SysDir { get; } = new(DirectoryBit, 100, 1);

    /// <summary>
    ///  Gets whether the file is a directory.
    /// </summary>
    internal bool IsDirectory => this != Free && (SerialHigh & DirectoryBit) != 0;
}
