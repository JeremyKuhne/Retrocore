// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The control store's configurations (<i>Alto Hardware Manual</i>, May 1979, section 8).
/// </summary>
public enum AltoControlStoreConfiguration
{
    /// <summary>
    ///  1K of ROM (ROM0) and 1K of RAM (RAM0), with one bank of S registers: every Alto has these.
    /// </summary>
    OneKRam,

    /// <summary>
    ///  2K of ROM (ROM0 and ROM1) and the 1K of RAM: the Alto II's 2K ROM option, with SW2K in position 51.
    /// </summary>
    TwoKRom,

    /// <summary>
    ///  ROM0 and 3K of RAM (RAM0-RAM2), with 8 banks of S registers: the Alto II's 3K RAM option.
    /// </summary>
    ThreeKRam,
}
