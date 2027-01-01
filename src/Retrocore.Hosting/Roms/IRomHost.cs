// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A machine whose ROMs come from the ROM library.
/// </summary>
internal interface IRomHost
{
    /// <summary>
    ///  Gets the known ROMs and sets it chooses from, or null when its ROMs don't come from the library.
    /// </summary>
    RomCatalog? RomCatalog { get; }

    /// <summary>
    ///  Gets the ROMs of the machine and of each card and drive in it that has some.
    /// </summary>
    IReadOnlyList<RomSelection> RomSelections { get; }
}
