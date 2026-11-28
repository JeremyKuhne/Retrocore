// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  How a machine wires the Commodore keyboard's keys into its 8 × 8 matrix.
/// </summary>
public enum CommodoreKeyboardLayout
{
    /// <summary>
    ///  The VIC-20's: a key's place is its <see cref="CommodoreKey"/> value.
    /// </summary>
    Vic20,

    /// <summary>
    ///  The 64's: a key's place is <see cref="CommodoreKeyboard.C64Place"/>.
    /// </summary>
    C64
}
