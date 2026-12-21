// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple3;

public sealed partial class Apple3JoystickPorts
{
    /// <summary>
    ///  Where the sticks are and what is pressed.
    /// </summary>
    /// <param name="Axes">Port B's X and Y inputs, then port A's, 0 to 255.</param>
    /// <param name="Buttons">The buttons and switches by their addresses, <c>$C060</c> to <c>$C063</c>.</param>
    private sealed record Positions(byte[] Axes, bool[] Buttons);
}
