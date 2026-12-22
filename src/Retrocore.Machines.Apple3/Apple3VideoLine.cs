// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple3;

/// <summary>
///  What the video hardware was set to as the beam started a line.
/// </summary>
/// <param name="Switches">
///  The video switches, <see cref="Apple3Bus.VideoSwitches"/>, without page 2 in an interlaced picture's first field.
/// </param>
/// <param name="Scroll">The smooth-scroll offset, or 0 when smooth scrolling is off.</param>
/// <param name="VideoOn">Whether the environment register turns video on.</param>
/// <param name="AppleII">Whether the machine is in Apple II emulation, whose video modes are the Apple II's.</param>
internal readonly record struct Apple3VideoLine(byte Switches, byte Scroll, bool VideoOn, bool AppleII);
