// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  An extended field's operand text parsed by an <see cref="ExtensionWordCodec"/>, ready for layout and encoding.
/// </summary>
public readonly struct ExtensionOperand
{
    /// <summary>
    ///  Gets the field's class.
    /// </summary>
    public byte FieldClass { get; init; }

    /// <summary>
    ///  Gets the field's opcode bits as the text gives them, such as a 68000 address's mode and register; a codec
    ///  may replace them when it encodes the value, as a short branch's displacement does.
    /// </summary>
    public uint Bits { get; init; }

    /// <summary>
    ///  Gets codec-defined details the text fixes, such as an index register or a register list.
    /// </summary>
    public uint Detail { get; init; }

    /// <summary>
    ///  Gets the one expression the assembler evaluates for the field, or empty when there is none.
    /// </summary>
    public ReadOnlyMemory<char> Expression { get; init; }

    /// <summary>
    ///  Gets the text of an index beside <see cref="Expression"/>, such as an 8086 far address's segment before it, that may
    ///  name constants, or empty when there is none.
    ///  <see cref="ExtensionWordCodec.TryResolve"/> makes it a number.
    /// </summary>
    public ReadOnlyMemory<char> Index { get; init; }

    /// <summary>
    ///  Gets the text of what an address is qualified by, such as a 68030 bit field's <c>offset:width</c>, that may
    ///  name constants, or empty when there is none. <see cref="ExtensionWordCodec.TryResolve"/> makes them numbers.
    /// </summary>
    public ReadOnlyMemory<char> Qualifier { get; init; }
}
