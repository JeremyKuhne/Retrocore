// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where a kernal has LOAD, and which kernals have it there.
/// </summary>
/// <param name="Load">LOAD's start.</param>
/// <param name="Loop">LOAD's loop for the program's bytes.</param>
/// <param name="Ready">
///  Where the routine that receives a byte goes on once the talker has let go of CLK, before it lets go of DATA.
/// </param>
/// <param name="StopPressed">The kernal's note of STOP's column while STOP is down.</param>
/// <param name="Hashes">The SHA-256, in upper case hexadecimal, of each kernal's 8K chip.</param>
internal readonly record struct SerialKernalLayout(
    ushort Load,
    ushort Loop,
    ushort Ready,
    byte StopPressed,
    IReadOnlyList<string> Hashes);
