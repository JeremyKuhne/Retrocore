// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What an address reaches on the ColecoVision.
/// </summary>
public enum ColecoMemoryArea
{
    /// <summary>
    ///  OS7, the 8K BIOS ROM, at <c>$0000</c>-<c>$1FFF</c>.
    /// </summary>
    Rom,

    /// <summary>
    ///  The expansion port's space, <c>$2000</c>-<c>$5FFF</c>, which reads 0 with nothing there, as in MAME.
    /// </summary>
    Expansion,

    /// <summary>
    ///  The 1K of RAM, at <c>$6000</c>-<c>$63FF</c> and repeated to <c>$7FFF</c>.
    /// </summary>
    Ram,

    /// <summary>
    ///  The cartridge, at <c>$8000</c>-<c>$FFFF</c>.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The Super Game Module's RAM, where it is enabled: 8K at <c>$0000</c>-<c>$1FFF</c> and 24K at
    ///  <c>$2000</c>-<c>$7FFF</c>.
    /// </summary>
    ModuleRam
}
