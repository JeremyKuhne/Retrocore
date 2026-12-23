// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  Mesa's virtual processor as a debugger sees it, read from <c>MesaIsa.txt</c>: its registers.
/// </summary>
/// <remarks>
///  <para>
///   An aligned byte code's operand is wherever its word ends, which an instruction set description's encodings don't
///   model, so the set has none; <see cref="MesaByteCodes"/> decodes the byte codes. As with
///   <see cref="AltoEmulatorIsa"/>, the assembler's catalog doesn't list it.
///  </para>
/// </remarks>
public static partial class MesaIsa
{
    /// <summary>
    ///  The instruction set's name.
    /// </summary>
    public const string Name = "Mesa";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set: the registers, and no encodings.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
