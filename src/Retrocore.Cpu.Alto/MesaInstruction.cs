// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  A decoded Mesa byte code, its places counted in bytes from the start of its code segment.
/// </summary>
/// <param name="Start">Where it starts.</param>
/// <param name="Next">Where the code after it starts, which is past an unused byte after an aligned one.</param>
/// <param name="Text">Its name and operands, in octal, a jump's as the place it goes to.</param>
/// <param name="Target">Where a jump goes, or <see langword="null"/> for another code.</param>
public readonly record struct MesaInstruction(int Start, int Next, string Text, int? Target);
