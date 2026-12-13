// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  A statically known code or data address reference.
/// </summary>
public readonly struct DisassemblyReference
{
    // The source's 24 bits below the kind's byte, so a reference packs into two words.
    private const int KindShift = InstructionEncoding.MaximumAddressBits;

    private readonly uint _sourceAndKind;

    /// <summary>
    ///  Creates an address reference.
    /// </summary>
    /// <param name="source">The referring instruction address, at most 24 bits.</param>
    /// <param name="target">The encoded address or resolved relative target.</param>
    /// <param name="kind">The reference semantics.</param>
    /// <exception cref="ArgumentOutOfRangeException">The kind is undefined, or the source is past 24 bits.</exception>
    public DisassemblyReference(uint source, uint target, DisassemblyReferenceKind kind)
    {
        if (!Enum.IsDefined(kind)) { throw new ArgumentOutOfRangeException(nameof(kind)); }
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(source, (uint)InstructionEncoding.MaximumAddressSpaceSize);
        _sourceAndKind = source | ((uint)kind << KindShift);
        Target = target;
    }

    /// <summary>
    ///  Gets the referring instruction address.
    /// </summary>
    public uint Source => _sourceAndKind & ((1u << KindShift) - 1);

    /// <summary>
    ///  Gets the referenced address; indexed references name the encoded base, not an effective address.
    /// </summary>
    public uint Target { get; }

    /// <summary>
    ///  Gets the reference semantics.
    /// </summary>
    public DisassemblyReferenceKind Kind => (DisassemblyReferenceKind)(_sourceAndKind >> KindShift);
}
