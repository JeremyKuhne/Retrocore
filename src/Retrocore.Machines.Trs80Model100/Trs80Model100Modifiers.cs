// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  The modifier keys a typed key is pressed with.
/// </summary>
[Flags]
internal enum Trs80Model100Modifiers : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  SHIFT.
    /// </summary>
    Shift = 1,

    /// <summary>
    ///  CTRL.
    /// </summary>
    Control = 2,

    /// <summary>
    ///  GRPH.
    /// </summary>
    Graph = 4,

    /// <summary>
    ///  CODE.
    /// </summary>
    Code = 8,

    /// <summary>
    ///  NUM.
    /// </summary>
    Num = 16
}
