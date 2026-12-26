// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The RS-232 board that a Tandy 1000 has in a slot, with what is at the other end of its line.
/// </summary>
public enum Tandy1000Serial
{
    /// <summary>
    ///  No board, as the machine was sold.
    /// </summary>
    None,

    /// <summary>
    ///  The board, with a device that is always ready.
    /// </summary>
    Line,

    /// <summary>
    ///  The board, with a mouse that speaks as Microsoft's does.
    /// </summary>
    Mouse
}
