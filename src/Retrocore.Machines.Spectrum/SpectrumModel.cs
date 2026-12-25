// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum models.
/// </summary>
public enum SpectrumModel
{
    /// <summary>
    ///  The ZX Spectrum of 1982 with 16K of RAM.
    /// </summary>
    Spectrum16K,

    /// <summary>
    ///  The ZX Spectrum of 1982 with 48K of RAM, and the Spectrum+ of 1984, which is one with another keyboard.
    /// </summary>
    Spectrum48K,

    /// <summary>
    ///  The ZX Spectrum 128 of 1986: 128K of RAM, a second ROM and a sound chip.
    /// </summary>
    Spectrum128,

    /// <summary>
    ///  Amstrad's grey ZX Spectrum +2 of 1986: a 128 with its own ROMs, a cassette recorder and two joystick ports.
    /// </summary>
    Plus2,

    /// <summary>
    ///  Amstrad's black ZX Spectrum +2A of 1987: a +3 with a cassette recorder in place of its disk drive.
    /// </summary>
    Plus2A,

    /// <summary>
    ///  Amstrad's ZX Spectrum +3 of 1987: 128K of RAM, four ROMs, a printer port and a 3-inch disk drive, with a
    ///  connector for another.
    /// </summary>
    Plus3
}
