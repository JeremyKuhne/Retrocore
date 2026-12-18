// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  The Texas Instruments TMS 9900's instruction-set description, read from <c>Tms9900Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   Opcode words are bit patterns, and <see cref="Tms9900ExtensionCodec"/> reads their general addresses and
///   extension words. Operands keep TI's forms: <c>R5</c>, <c>*R5</c>, <c>*R5+</c>, <c>@LABEL</c> and
///   <c>@LABEL(R5)</c>. Numbers use the native <c>$</c> hexadecimal rather than TI's <c>&gt;</c>.
///  </para>
/// </remarks>
public static partial class Tms9900Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the TMS 9900 with.
    /// </summary>
    public const string Name = "TMS9900";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the TMS 9900's instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
