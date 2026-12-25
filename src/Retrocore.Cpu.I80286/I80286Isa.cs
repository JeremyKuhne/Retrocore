// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Isa;

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The Intel 80286's instruction-set description, read from <c>I80286Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   It has the 8086's instructions and syntax, with the 80286's own, and <see cref="I8086ExtensionCodec"/> reads its
///   operands. As in <see cref="I8086Isa"/>, a prefix is an instruction of its own.
///  </para>
/// </remarks>
public static partial class I80286Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the 80286 with.
    /// </summary>
    public const string Name = "I80286";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set of the 80286.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
