// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A procedure in a segment of a p-System IV.0 code file. Offsets are in bytes from the start of the segment.
/// </summary>
/// <param name="Number">Its number, from 1, which calls use.</param>
/// <param name="Entry">Where its code starts.</param>
/// <param name="Exit">Where the code that returns starts, or 0 for native code.</param>
/// <param name="End">The end of the space its code can take: where the next thing in the segment starts.</param>
/// <param name="DataSize">Its local variables' size in words, without its parameters.</param>
/// <param name="IsNative">Whether its code starts as native code rather than p-code.</param>
public sealed record PSystemProcedure(int Number, int Entry, int Exit, int End, int DataSize, bool IsNative);
