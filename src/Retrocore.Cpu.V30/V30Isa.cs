// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.V30;

/// <summary>
///  The NEC V30's instruction-set description, read from <c>V30Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   It has the 8086's instructions and syntax, with the V30's own, and <see cref="I8086ExtensionCodec"/> reads its
///   operands. As in <see cref="I8086Isa"/>, a prefix is an instruction of its own.
///  </para>
/// </remarks>
public static partial class V30Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the V30 with.
    /// </summary>
    public const string Name = "V30";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set of the V30.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
