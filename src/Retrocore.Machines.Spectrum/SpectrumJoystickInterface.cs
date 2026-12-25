// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  What joins joysticks to a Spectrum, which has no socket for one until the +2.
/// </summary>
public enum SpectrumJoystickInterface
{
    /// <summary>
    ///  Nothing.
    /// </summary>
    None,

    /// <summary>
    ///  A Kempston interface, with one joystick at port <c>$1F</c>: a 1 for a closed switch.
    /// </summary>
    Kempston,

    /// <summary>
    ///  The ZX Interface 2, or the +2's own sockets: two joysticks that press the number keys, the first 6 to 0 for
    ///  left, right, down, up and fire, and the second 1 to 5 (<i>ZX Spectrum +2</i> manual, chapter 8, part 23).
    /// </summary>
    Sinclair,

    /// <summary>
    ///  A cursor interface, such as Protek's or AGF's: one joystick that presses the keys with arrows, 5 to 8, and 0
    ///  for fire.
    /// </summary>
    Cursor
}
