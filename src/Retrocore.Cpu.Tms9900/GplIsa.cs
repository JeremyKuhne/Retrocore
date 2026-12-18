// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  GPL's instruction-set description, read from <c>GplIsa.txt</c>: the byte code the TI-99/4A's console ROM
///  interprets from GROM, beside the TMS 9900's own.
/// </summary>
/// <remarks>
///  <para>
///   Opcodes are bytes given as 8-bit patterns, and <see cref="GplExtensionCodec"/> reads their operands. Operands keep
///   the GPL Programmer's Guide's forms (<c>@a</c>, <c>*a(i)</c>, <c>RAM(@a)</c>, <c>ROM(a)</c>) with the native
///   <c>$</c> hexadecimal. It lives with the TMS 9900 because the assembler and the debugger take their instruction
///   sets from the CPU projects.
///  </para>
/// </remarks>
public static partial class GplIsa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects GPL with.
    /// </summary>
    public const string Name = "GPL";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets GPL's instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
