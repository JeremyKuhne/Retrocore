// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A joystick plugged into a Game Control Adapter.
/// </summary>
/// <param name="X">The clocks that the horizontal potentiometer's one-shot stays on.</param>
/// <param name="Y">The clocks that the vertical potentiometer's one-shot stays on.</param>
/// <param name="Button1">Whether the first button is pressed.</param>
/// <param name="Button2">Whether the second button is pressed.</param>
internal sealed record PcJoystick(int X, int Y, bool Button1, bool Button2);
