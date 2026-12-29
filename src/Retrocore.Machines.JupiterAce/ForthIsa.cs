// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The Jupiter Ace's FORTH as a debugger sees it, read from <c>ForthIsa.txt</c>: its registers.
/// </summary>
/// <remarks>
///  <para>
///   A FORTH word that <c>:</c> made is a list of other words' addresses, which an instruction set description's
///   encodings don't model, so the set has none, and the assembler's catalog doesn't list it.
///  </para>
/// </remarks>
public static partial class ForthIsa
{
    /// <summary>
    ///  The instruction set's name.
    /// </summary>
    public const string Name = "FORTH";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set: the registers, and no encodings.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
