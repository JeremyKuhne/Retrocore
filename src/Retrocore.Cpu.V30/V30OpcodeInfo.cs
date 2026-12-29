// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  What an opcode decodes to.
/// </summary>
/// <param name="Routine">The routine that runs it.</param>
/// <param name="Traits">What the decoder does before that.</param>
internal readonly record struct V30OpcodeInfo(V30Routine Routine, V30OpcodeTraits Traits)
{
    /// <summary>
    ///  Gets whether a ModR/M byte follows.
    /// </summary>
    internal bool HasModRM => (Traits & V30OpcodeTraits.ModRM) != 0;

    /// <summary>
    ///  Gets whether the memory operand is transferred before the routine runs.
    /// </summary>
    internal bool UsesOperandFirst => (Traits & (V30OpcodeTraits.Reads | V30OpcodeTraits.Writes)) != 0;
}
