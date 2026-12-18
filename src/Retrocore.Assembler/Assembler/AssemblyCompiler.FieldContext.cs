// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

internal static partial class AssemblyCompiler
{
    /// <summary>
    ///  What every field of one instruction is written against.
    /// </summary>
    /// <param name="OpcodeByte">Where the last opcode byte is, which an opcode field is written into.</param>
    /// <param name="Next">The address after the instruction, which relative fields count from.</param>
    /// <param name="Address">The instruction's logical address, before advancing its PC.</param>
    /// <param name="Codes">The set's byte order and address geometry.</param>
    /// <param name="Form">The operand's bank metadata.</param>
    /// <param name="Line">The input-model statement index for diagnostics.</param>
    /// <param name="ForcesAbsolute">Whether an absolute operand was explicitly requested.</param>
    /// <param name="ForcesZeroPage">Whether a direct-page operand was explicitly requested.</param>
    /// <param name="Ca65Syntax">Whether to honor ca65 segment address sizes.</param>
    private readonly record struct FieldContext(
        int OpcodeByte,
        int Next,
        int Address,
        InstructionSet Codes,
        OperandForm Form,
        int Line,
        bool ForcesAbsolute,
        bool ForcesZeroPage,
        bool Ca65Syntax = false);
}
