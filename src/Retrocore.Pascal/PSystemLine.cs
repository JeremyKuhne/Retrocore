// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  A line of a disassembled procedure of a p-System IV.0 code file.
/// </summary>
/// <param name="Offset">Where the instruction is, in bytes from the start of its segment.</param>
/// <param name="Text">The instruction.</param>
/// <param name="Comment">What its parameters stand for or what is known of its code, or nothing.</param>
public sealed record PSystemLine(int Offset, string Text, string Comment);
