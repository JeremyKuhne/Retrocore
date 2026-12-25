// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  What an address reaches on a Spectrum.
/// </summary>
public enum SpectrumMemoryArea
{
    /// <summary>
    ///  The ROM, at <c>$0000</c>-<c>$3FFF</c>.
    /// </summary>
    Rom,

    /// <summary>
    ///  The RAM.
    /// </summary>
    Ram,

    /// <summary>
    ///  Nothing: from <c>$8000</c> on a 16K machine.
    /// </summary>
    Empty,

    /// <summary>
    ///  A cartridge in the ZX Interface 2, in place of the ROM.
    /// </summary>
    Cartridge
}
