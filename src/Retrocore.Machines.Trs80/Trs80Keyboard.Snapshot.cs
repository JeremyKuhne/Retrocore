// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Keyboard
{
    /// <summary>
    ///  The keyboard's state and the keys still to type.
    /// </summary>
    /// <param name="State">The matrix and typing.</param>
    /// <param name="Typed">The keys still to type, in order.</param>
    internal readonly record struct Snapshot(State State, (Trs80Key Key, bool Shift, Trs80Key? Lead)[] Typed);
}
