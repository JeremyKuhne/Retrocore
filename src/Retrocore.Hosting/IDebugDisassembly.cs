// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor that writes its own instructions for the Disassembly view, where its instruction set's encodings
///  can't: the debugger decodes with it instead of the instruction set's description.
/// </summary>
/// <remarks>
///  <para>
///   The Alto's emulated instructions are words in word-addressed memory, which an instruction set description, whose
///   encodings are bytes, doesn't model; its debug target writes them itself.
///  </para>
/// </remarks>
internal interface IDebugDisassembly
{
    /// <summary>
    ///  Gets the bytes the instructions are aligned to.
    /// </summary>
    int InstructionAlignment { get; }

    /// <summary>
    ///  Writes the instruction at an address, or what is there when no instruction starts at it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="available">The bytes there are from the address to the end of memory, at least 1.</param>
    /// <returns>The bytes it takes, from 1 to <paramref name="available"/>, and its text.</returns>
    (int Size, string Text) Disassemble(uint address, int available);
}
