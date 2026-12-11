// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M68000;

/// <summary>
///  Reads the 68000's ext fields: effective addresses and the extension words they select, immediates, branch
///  displacements and <c>MOVEM</c>'s register lists.
/// </summary>
/// <remarks>
///  <para>
///   An effective address's bits are its mode, then its register: mode 0 is a data register, 1 an address
///   register, 2 <c>[An]</c>, 3 <c>[An]+</c>, 4 <c>-[An]</c>, 5 <c>[d16,An]</c> and 6 <c>[d8,An,Xn]</c>, each with a
///   word of extension but the first five; mode 7 picks by register: 0 a short absolute address (a word), 1 a long
///   one (two words), 2 <c>[d16,PC]</c>, 3 <c>[d8,PC,Xn]</c> (a word each) and 4 an immediate. An address's class
///   is an addressing category of the M68000 Family Programmer's Reference Manual, as <c>data-alterable</c>, or
///   the modes one instruction takes: <c>bit-test</c> for <c>BTST #n</c> and <c>movem-load</c> for <c>MOVEM</c>'s
///   loads. One that allows an immediate names its size, as <c>data.w</c>, since a byte or word immediate takes a
///   word and a long one two. The other classes are <c>immediate</c> (with a size), <c>branch</c>,
///   <c>branch-word</c>, <c>list</c> and <c>list-reversed</c>.
///  </para>
/// </remarks>
public sealed class M68000ExtensionCodec : ExtensionWordCodec
{
    private const int SizeShift = 4;
    private const byte CategoryMask = 0x0F;

    // Modes 0-6, then mode 7's registers 0-4, as bits of a mask.
    private const ushort DataRegister = 1 << 0;
    private const ushort AddressRegister = 1 << 1;
    private const ushort Indirect = 1 << 2;
    private const ushort Postincrement = 1 << 3;
    private const ushort Predecrement = 1 << 4;
    private const ushort Displacement = 1 << 5;
    private const ushort Indexed = 1 << 6;
    private const ushort AbsoluteShort = 1 << 7;
    private const ushort AbsoluteLong = 1 << 8;
    private const ushort ProgramDisplacement = 1 << 9;
    private const ushort ProgramIndexed = 1 << 10;
    private const ushort Immediate = 1 << 11;

    private const ushort Absolute = AbsoluteShort | AbsoluteLong;
    private const ushort Program = ProgramDisplacement | ProgramIndexed;
    private const ushort Registers = DataRegister | AddressRegister;
    private const ushort Stepping = Postincrement | Predecrement;
    private const ushort Control = Indirect | Displacement | Indexed | Absolute | Program;
    private const ushort Alterable = Registers | Indirect | Stepping | Displacement | Indexed | Absolute;

    private const ushort All = Alterable | ProgramDisplacement | ProgramIndexed | Immediate;

    // The classes by name; immediate, and a category whose modes include an immediate, take a size, the others none.
    private static readonly (string Name, M68000ExtensionCategory Category, ushort Modes)[] s_categories =
    [
        ("all", M68000ExtensionCategory.Address, All),
        ("data", M68000ExtensionCategory.Address, All & ~AddressRegister),
        ("memory", M68000ExtensionCategory.Address, All & ~(DataRegister | AddressRegister)),
        ("control", M68000ExtensionCategory.Address, Control),
        ("alterable", M68000ExtensionCategory.Address, Alterable),
        ("data-alterable", M68000ExtensionCategory.Address, Alterable & ~AddressRegister),
        ("memory-alterable", M68000ExtensionCategory.Address, Alterable & ~(DataRegister | AddressRegister)),
        ("control-alterable", M68000ExtensionCategory.Address, Control & Alterable),
        ("bit-test", M68000ExtensionCategory.Address, All & ~(AddressRegister | Immediate)),
        ("movem-load", M68000ExtensionCategory.Address, Control | Postincrement),
        ("immediate", M68000ExtensionCategory.Immediate, 0),
        ("branch", M68000ExtensionCategory.Branch, 0),
        ("branch-word", M68000ExtensionCategory.BranchWord, 0),
        ("list", M68000ExtensionCategory.List, 0),
        ("list-reversed", M68000ExtensionCategory.ReversedList, 0)
    ];

    private M68000ExtensionCodec()
    {
    }

    /// <summary>
    ///  Gets the codec.
    /// </summary>
    public static M68000ExtensionCodec Instance { get; } = new();

    /// <inheritdoc/>
    public override bool TryGetClass(string name, out byte fieldClass)
    {
        ArgumentNullException.ThrowIfNull(name);
        fieldClass = 0;
        int size = 0;
        string category = name;
        int dot = name.LastIndexOf('.');
        if (dot >= 0)
        {
            size = name[(dot + 1)..] switch
            {
                "b" => 1,
                "w" => 2,
                "l" => 3,
                _ => -1
            };

            if (size < 0) { return false; }
            category = name[..dot];
        }

        for (int index = 0; index < s_categories.Length; index++)
        {
            (string known, M68000ExtensionCategory kind, ushort modes) = s_categories[index];
            if (known != category) { continue; }

            // A size is needed exactly where an immediate can be.
            bool sized = kind == M68000ExtensionCategory.Immediate || (modes & Immediate) != 0;
            if (sized != (size != 0)) { return false; }
            fieldClass = (byte)(index | (size << SizeShift));
            return true;
        }

        return false;
    }

    /// <inheritdoc/>
    public override bool IsValid(byte fieldClass, uint bits)
    {
        (_, M68000ExtensionCategory kind, ushort modes) = s_categories[fieldClass & CategoryMask];
        return kind != M68000ExtensionCategory.Address || (modes & ModeBit(bits)) != 0;
    }

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        int operandSize = fieldClass >> SizeShift;
        size = kind switch
        {
            M68000ExtensionCategory.Immediate => operandSize == 3 ? 4 : 2,
            M68000ExtensionCategory.Branch => bits == 0 ? 2 : 0,
            M68000ExtensionCategory.Address => ModeBit(bits) switch
            {
                Displacement or Indexed or AbsoluteShort or ProgramDisplacement or ProgramIndexed => 2,
                AbsoluteLong => 4,
                Immediate => operandSize == 3 ? 4 : 2,
                _ => 0
            },
            _ => 2
        };

        return extension.Length >= size;
    }

    // The mode's bit in a category's mask; 0 for mode 7's registers 5-7, which no category allows.
    private static ushort ModeBit(uint bits)
    {
        uint mode = (bits >> 3) & 7;
        uint register = bits & 7;
        return mode < 7 ? (ushort)(1 << (int)mode) : register <= 4 ? (ushort)(AbsoluteShort << (int)register) : (ushort)0;
    }
}
