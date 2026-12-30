// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

/// <summary>
///  How <see cref="Trs80Keyboard.Type"/> presses the characters that no keycap shows, such as ^, [ and ], as the
///  running system reads the keys.
/// </summary>
internal enum Trs80TypedSymbols : byte
{
    /// <summary>
    ///  A ROM, or a DOS that runs with the Model III's memory map: ^ and [ are the up arrow on Level II, and SHIFT with
    ///  arrows on Level I.
    /// </summary>
    Rom,

    /// <summary>
    ///  TRSDOS 6 and LS-DOS on the Model 4 and 4P: they are typed with CLEAR, some with SHIFT too.
    /// </summary>
    Trsdos6,

    /// <summary>
    ///  Montezuma Micro's CP/M 2.2 on the Model 4: they are typed with CTRL.
    /// </summary>
    Cpm
}
