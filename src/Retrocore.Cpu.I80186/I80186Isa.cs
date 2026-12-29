// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.I80186;

/// <summary>
///  The Intel 80186's instruction-set description, read from <c>I80186Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   It has the 8086's instructions and syntax, with those the 80186 adds, and <see cref="I8086ExtensionCodec"/> reads
///   its operands. As in <see cref="I8086Isa"/>, a prefix is an instruction of its own.
///  </para>
/// </remarks>
public static partial class I80186Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the 80186 with.
    /// </summary>
    public const string Name = "I80186";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set of the 80186.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
