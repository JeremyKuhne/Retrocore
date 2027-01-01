// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A file that holds a known ROM's bytes.
/// </summary>
/// <param name="Path">The file, or the <c>.zip</c> it is in.</param>
/// <param name="Entry">Its name inside the <c>.zip</c>, or null when it is a file of its own.</param>
/// <param name="Key">Its bytes' key.</param>
internal sealed record RomFile(string Path, string? Entry, RomKey Key)
{
    /// <summary>
    ///  Gets the file as it is shown, such as <c>D:\ROMs\apple2ee.zip, 342-0303-a.e8</c>.
    /// </summary>
    internal string Display => Entry is null ? Path : $"{Path}, {Entry}";
}
