// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  What an Apple IIgs address reaches under the current memory map.
/// </summary>
public enum Apple2gsMemoryArea
{
    /// <summary>
    ///  Nothing answers: a bank with no memory, an empty slot's ROM space, or a write to ROM.
    /// </summary>
    None,

    /// <summary>
    ///  The FPI's RAM: banks <c>$00</c> up.
    /// </summary>
    FastRam,

    /// <summary>
    ///  The Mega II's RAM: banks <c>$E0</c> and <c>$E1</c>.
    /// </summary>
    SlowRam,

    /// <summary>
    ///  The FPI's ROM: the top banks, and where banks <c>$00</c>, <c>$01</c>, <c>$E0</c> and <c>$E1</c> show it.
    /// </summary>
    Rom,

    /// <summary>
    ///  The soft switches and device registers of <c>$C000</c>-<c>$C0FF</c>.
    /// </summary>
    Io,

    /// <summary>
    ///  A card's ROM, registers or RAM, in its slot's page or at <c>$C800</c>-<c>$CFFF</c>.
    /// </summary>
    Card
}