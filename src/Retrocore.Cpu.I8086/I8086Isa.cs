// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.I8086;

/// <summary>
///  The Intel 8086's and 8088's instruction-set description, read from <c>I8086Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   Both processors run the same instructions. Opcodes are bit patterns of one byte, or of two where the second byte
///   holds operands or selects the instruction, and <see cref="I8086ExtensionCodec"/> reads the operands. A prefix is
///   an instruction of its own, so a processor steps over the prefixes with the instruction they apply to while a
///   listing shows them on lines before it.
///  </para>
/// </remarks>
public static partial class I8086Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the 8086 with.
    /// </summary>
    public const string Name = "I8086";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set of the 8086 and 8088.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
