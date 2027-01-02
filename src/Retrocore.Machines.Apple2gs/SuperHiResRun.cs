// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  Pixels side by side on a Super Hi-Res line that repeat every few, as <see cref="Apple2gsMonitor.Blended"/> looks
///  for.
/// </summary>
/// <param name="First">The first pixel.</param>
/// <param name="End">The pixel after the last.</param>
/// <param name="Color">Their mean color, <c>0xAABBGGRR</c>.</param>
/// <param name="Lines">The lines, down to this one, that touching runs of the color have gone on for.</param>
/// <param name="IsBlended">Whether they are shown as it.</param>
internal readonly record struct SuperHiResRun(int First, int End, uint Color, int Lines, bool IsBlended);
