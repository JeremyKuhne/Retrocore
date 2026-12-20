// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis;
using System.Collections.Immutable;

namespace Retrocore.Generators;

/// <summary>
///  Value-equatable snapshot of the 6502 opcode enums read from a compilation.
/// </summary>
/// <param name="IsValid">
///  Whether Instruction and AddressMode are unique byte enums and ProcessorVariant is an enum.
/// </param>
/// <param name="Instructions">Sorted Instruction enum members.</param>
/// <param name="Modes">Sorted AddressMode enum members.</param>
/// <param name="Variants">Sorted ProcessorVariant enum member names.</param>
internal readonly record struct OpcodeEnumSnapshot(
    bool IsValid,
    EquatableArray<EnumMemberValue> Instructions,
    EquatableArray<EnumMemberValue> Modes,
    EquatableArray<string> Variants)
{
    /// <summary>
    ///  Extracts the 6502 opcode enum values from a compilation without retaining symbols.
    /// </summary>
    /// <param name="compilation">The compilation to inspect.</param>
    /// <returns>A value-equatable snapshot.</returns>
    internal static OpcodeEnumSnapshot Read(Compilation compilation)
    {
        EquatableArray<EnumMemberValue>? instructions = ReadByteEnum(compilation, "Retrocore.Cpu.M6502.Instruction");
        EquatableArray<EnumMemberValue>? modes = ReadByteEnum(compilation, "Retrocore.Cpu.M6502.AddressMode");
        INamedTypeSymbol? variantType = compilation.GetTypeByMetadataName("Retrocore.Cpu.M6502.ProcessorVariant");
        if (instructions is null || modes is null || variantType?.TypeKind != TypeKind.Enum)
        {
            return default;
        }

        ImmutableArray<string>.Builder variants = ImmutableArray.CreateBuilder<string>();
        foreach (ISymbol member in variantType.GetMembers())
        {
            if (member is IFieldSymbol { HasConstantValue: true } field)
            {
                variants.Add(field.Name);
            }
        }

        variants.Sort(StringComparer.Ordinal);
        return new(IsValid: true, instructions.Value, modes.Value, new(variants.ToImmutable()));
    }

    private static EquatableArray<EnumMemberValue>? ReadByteEnum(Compilation compilation, string metadataName)
    {
        INamedTypeSymbol? symbol = compilation.GetTypeByMetadataName(metadataName);
        if (symbol?.TypeKind != TypeKind.Enum || symbol.EnumUnderlyingType?.SpecialType != SpecialType.System_Byte)
        {
            return null;
        }

        ImmutableArray<EnumMemberValue>.Builder result = ImmutableArray.CreateBuilder<EnumMemberValue>();
        HashSet<byte> values = [];
        foreach (ISymbol member in symbol.GetMembers())
        {
            if (member is not IFieldSymbol { HasConstantValue: true } field) { continue; }
            if (field.ConstantValue is not byte value || !values.Add(value)) { return null; }
            result.Add(new(field.Name, value));
        }

        result.Sort(static (left, right) => StringComparer.Ordinal.Compare(left.Name, right.Name));
        return new(result.ToImmutable());
    }
}