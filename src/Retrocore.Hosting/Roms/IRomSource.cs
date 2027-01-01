// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A place ROMs are looked for in, such as a folder or an SDK.
/// </summary>
internal interface IRomSource
{
    /// <summary>
    ///  Gets its name as it is shown, such as a folder's path.
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Finds a ROM.
    /// </summary>
    /// <param name="rom">The ROM.</param>
    /// <returns>Where it is, or null when this place doesn't have it.</returns>
    RomFound? Find(RomEntry rom);
}
