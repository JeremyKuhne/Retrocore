// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  A line of <see cref="CodeListing"/>'s for bytes that are edited.
/// </summary>
/// <param name="Offset">Where the line's first byte is in the file.</param>
/// <param name="Size">How many bytes of the file it shows.</param>
/// <param name="Text">The instruction, or the bytes as data.</param>
/// <param name="Instruction">The instruction, or <see langword="null"/> for bytes that are none.</param>
/// <param name="Address">Where the line's first byte loads, or <see langword="null"/> for one that does not.</param>
/// <param name="Kind">Whether it is code, data or neither for sure, as <see cref="CodeMap"/> tells.</param>
internal readonly record struct CodeLine(
    int Offset,
    int Size,
    string Text,
    DisassembledInstruction? Instruction,
    int? Address,
    CodeKind Kind);
