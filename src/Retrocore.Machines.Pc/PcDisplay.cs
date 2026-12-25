// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The display the switches on the IBM PC's system board name, which the BIOS starts.
/// </summary>
public enum PcDisplay
{
    /// <summary>
    ///  None, or an adapter with a BIOS of its own, as the Enhanced Graphics Adapter's.
    /// </summary>
    None,

    /// <summary>
    ///  A color/graphics adapter, started with 40 columns.
    /// </summary>
    Color40,

    /// <summary>
    ///  A color/graphics adapter, started with 80 columns.
    /// </summary>
    Color80,

    /// <summary>
    ///  A monochrome adapter.
    /// </summary>
    Monochrome
}
