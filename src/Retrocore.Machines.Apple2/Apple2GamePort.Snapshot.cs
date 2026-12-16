// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2GamePort
{
    /// <summary>
    ///  The game port's captured state, from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="Paddles">A copy of the four paddles' positions.</param>
    /// <param name="Buttons">A copy of the three buttons.</param>
    /// <param name="Triggered">The cycle the paddle timers were last started in, if they have been.</param>
    internal readonly record struct Snapshot(byte[] Paddles, bool[] Buttons, ulong? Triggered);
}
