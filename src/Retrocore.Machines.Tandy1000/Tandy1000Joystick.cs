// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  A joystick plugged into a Tandy 1000.
/// </summary>
/// <param name="X">The dots the ramp takes to pass the horizontal potentiometer's voltage.</param>
/// <param name="Y">The dots the ramp takes to pass the vertical potentiometer's voltage.</param>
/// <param name="Button1">Whether the first button is pressed.</param>
/// <param name="Button2">Whether the second button is pressed.</param>
internal sealed record Tandy1000Joystick(int X, int Y, bool Button1, bool Button2);
