// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The Alto's emulated instruction set as a debugger sees it, read from <c>AltoEmulatorIsa.txt</c>: its registers.
/// </summary>
/// <remarks>
///  <para>
///   The emulator's instructions are 16-bit words in word-addressed memory, which the byte-oriented encodings of an
///   instruction set description don't model, so the set has none; <see cref="AltoEmulatorDisassembler"/> writes the
///   instructions. As with <see cref="AltoMicrocodeIsa"/>, it is built with <see cref="InstructionSet.MacroOnly"/>,
///   and the assembler's catalog doesn't list it yet.
///  </para>
/// </remarks>
public static partial class AltoEmulatorIsa
{
    /// <summary>
    ///  The instruction set's name.
    /// </summary>
    public const string Name = "AltoEmulator";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set: the registers, and no encodings.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
