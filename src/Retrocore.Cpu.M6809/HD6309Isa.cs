// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The Hitachi HD6309's instruction-set description, read from <c>HD6309Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   The syntax is <see cref="M6809Isa"/>'s with the mnemonics of The 6309 Book (Burke &amp; Burke): <c>W</c> can
///   index, <c>TFM X+,Y+</c> moves a block, <c>OIM #$80,FLAGS</c> works on memory, and <c>LDBT A,7,FLAGS,2</c> and
///   the other bit instructions take a register, its bit, a direct-page address and its bit.
///  </para>
/// </remarks>
public static partial class HD6309Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the HD6309 with.
    /// </summary>
    public const string Name = "HD6309";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the HD6309's instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
