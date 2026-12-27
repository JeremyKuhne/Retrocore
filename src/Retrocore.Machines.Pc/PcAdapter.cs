// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The display adapter in one of the IBM PC's slots.
/// </summary>
public enum PcAdapter
{
    /// <summary>
    ///  IBM's Color/Graphics Monitor Adapter.
    /// </summary>
    Cga,

    /// <summary>
    ///  IBM's Enhanced Graphics Adapter.
    /// </summary>
    Ega,

    /// <summary>
    ///  IBM's Monochrome Display and Printer Adapter.
    /// </summary>
    Mda,

    /// <summary>
    ///  IBM's PS/2 Display Adapter, a VGA on a card.
    /// </summary>
    Vga
}
