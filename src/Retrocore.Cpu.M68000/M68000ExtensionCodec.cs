// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M68000;

/// <summary>
///  Reads and writes the 68000's ext fields: effective addresses and the extension words they select, immediates,
///  branch displacements and <c>MOVEM</c>'s register lists.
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
///   <c>branch-word</c>, <c>displacement</c>, <c>list</c> and <c>list-reversed</c>.
///  </para>
/// </remarks>
public sealed partial class M68000ExtensionCodec : ExtensionWordCodec
{
    private const int SizeShift = 4;
    // The category index is the class's low four bits, so there can be at most 16 categories.
    private const byte CategoryMask = 0x0F;

    // An index word's bits 8-10, in its high byte, which the 68000 ignores.
    private const byte IgnoredIndexBits = 0x07;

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

    // The 68000's 24-bit addresses, as six digits; M68000Isa.txt's address-bits must match.
    private const uint AddressMask = 0xFF_FFFF;
    private const int AddressDigits = 6;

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
        ("displacement", M68000ExtensionCategory.Displacement, 0),
        ("list", M68000ExtensionCategory.List, 0),
        ("list-reversed", M68000ExtensionCategory.ReversedList, 0)
    ];

    private M68000ExtensionCodec()
    {
        System.Diagnostics.Debug.Assert(s_categories.Length <= CategoryMask + 1, "A category index must fit below the size bits.");
    }

    /// <summary>
    ///  Gets the codec.
    /// </summary>
    public static M68000ExtensionCodec Instance { get; } = new();

    /// <inheritdoc/>
    public override int? RequiredAddressBits => 24;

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

        // A short branch's zero displacement is the word branch's opcode.
        return kind switch
        {
            M68000ExtensionCategory.Address => (modes & ModeBit(bits)) != 0,
            M68000ExtensionCategory.Branch => bits != 0,
            _ => true
        };
    }

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        int operandSize = fieldClass >> SizeShift;
        size = kind switch
        {
            M68000ExtensionCategory.Immediate => operandSize == 3 ? 4 : 2,
            M68000ExtensionCategory.Branch => 0,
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

    /// <inheritdoc/>
    public override uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        int operandSize = fieldClass >> SizeShift;
        return unchecked(kind switch
        {
            M68000ExtensionCategory.Immediate => ImmediateValue(operandSize, extension),
            M68000ExtensionCategory.Branch => extensionAddress + (uint)(sbyte)bits,
            M68000ExtensionCategory.BranchWord => extensionAddress + (uint)(short)Word(extension),
            M68000ExtensionCategory.Displacement => (uint)(short)Word(extension),
            M68000ExtensionCategory.List => Word(extension),
            M68000ExtensionCategory.ReversedList => Reverse(Word(extension)),
            _ => ModeBit(bits) switch
            {
                AbsoluteShort => (uint)(short)Word(extension),
                AbsoluteLong => Long(extension),
                ProgramDisplacement => extensionAddress + (uint)(short)Word(extension),
                // Not a static target, so no caller wraps it; the base address wraps here.
                ProgramIndexed => (extensionAddress + (uint)(sbyte)extension[1]) & AddressMask,
                Immediate => ImmediateValue(operandSize, extension),
                _ => bits
            }
        });
    }

    /// <inheritdoc/>
    public override ExtensionReference GetReference(byte fieldClass, uint bits)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        return kind switch
        {
            M68000ExtensionCategory.Branch or M68000ExtensionCategory.BranchWord => ExtensionReference.Target,
            M68000ExtensionCategory.Address => ModeBit(bits) switch
            {
                // An indexed address depends on a register, so only the displacement alone is a static target.
                ProgramDisplacement => ExtensionReference.Target,
                AbsoluteShort or AbsoluteLong => ExtensionReference.Address,
                _ => ExtensionReference.None
            },
            _ => ExtensionReference.None
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Memory operands are in brackets: <c>[A0]</c>, <c>[A0]+</c>, <c>-[A0]</c>, <c>[$0008,A0]</c>,
    ///   <c>[-$02,A0,D1.W]</c>, a short absolute address as <c>[$8000].W</c> and a long one as <c>[$FC0000]</c>.
    ///   A PC-relative address shows its target, as <c>[$FC1234,PC]</c>, as a branch does. A register list is
    ///   <c>D0-D3/A6</c>, whichever way its word lists the registers, and an empty one <c>#$0000</c>. A byte
    ///   immediate whose word's high byte is set shows the whole word, as <c>#$1234</c>; an index word's bits 8-10,
    ///   which the 68000 also ignores, do not show.
    ///  </para>
    /// </remarks>
    public override void Format(
        byte fieldClass,
        uint bits,
        ReadOnlySpan<byte> extension,
        uint extensionAddress,
        Span<char> buffer,
        ref int length)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        int operandSize = fieldClass >> SizeShift;
        uint value = Decode(fieldClass, bits, extension, extensionAddress);
        switch (kind)
        {
            case M68000ExtensionCategory.Immediate:
                AppendImmediate(buffer, ref length, operandSize, value, extension);
                return;
            case M68000ExtensionCategory.Displacement:
                AppendSigned(buffer, ref length, (int)value, 4);
                return;
            case M68000ExtensionCategory.Branch or M68000ExtensionCategory.BranchWord:
                AppendHex(buffer, ref length, value & AddressMask, AddressDigits);
                return;
            case M68000ExtensionCategory.List or M68000ExtensionCategory.ReversedList:
                AppendList(buffer, ref length, value);
                return;
        }

        int register = (int)(bits & 7);
        switch (ModeBit(bits))
        {
            case DataRegister:
                AppendRegister(buffer, ref length, register);
                break;
            case AddressRegister:
                AppendRegister(buffer, ref length, register + 8);
                break;
            case Indirect or Postincrement:
                buffer[length++] = '[';
                AppendRegister(buffer, ref length, register + 8);
                buffer[length++] = ']';
                if ((bits >> 3) == 3) { buffer[length++] = '+'; }
                break;
            case Predecrement:
                buffer[length++] = '-';
                buffer[length++] = '[';
                AppendRegister(buffer, ref length, register + 8);
                buffer[length++] = ']';
                break;
            case Displacement:
                buffer[length++] = '[';
                AppendSigned(buffer, ref length, (short)Word(extension), 4);
                buffer[length++] = ',';
                AppendRegister(buffer, ref length, register + 8);
                buffer[length++] = ']';
                break;
            case Indexed:
                buffer[length++] = '[';
                AppendSigned(buffer, ref length, (sbyte)extension[1], 2);
                buffer[length++] = ',';
                AppendRegister(buffer, ref length, register + 8);
                AppendIndex(buffer, ref length, extension[0]);
                break;
            case AbsoluteShort:
                buffer[length++] = '[';
                AppendHex(buffer, ref length, Word(extension), 4);
                buffer[length++] = ']';
                buffer[length++] = '.';
                buffer[length++] = 'W';
                break;
            case AbsoluteLong:
                // The 68000 ignores the top byte; it shows only when set, so the bytes still assemble back.
                buffer[length++] = '[';
                AppendHex(buffer, ref length, value, value > AddressMask ? 8 : AddressDigits);
                buffer[length++] = ']';
                break;
            case ProgramDisplacement:
                buffer[length++] = '[';
                AppendHex(buffer, ref length, value & AddressMask, AddressDigits);
                buffer[length++] = ',';
                buffer[length++] = 'P';
                buffer[length++] = 'C';
                buffer[length++] = ']';
                break;
            case ProgramIndexed:
                buffer[length++] = '[';
                AppendHex(buffer, ref length, value & AddressMask, AddressDigits);
                buffer[length++] = ',';
                buffer[length++] = 'P';
                buffer[length++] = 'C';
                AppendIndex(buffer, ref length, extension[0]);
                break;
            default:
                buffer[length++] = '#';
                AppendImmediate(buffer, ref length, operandSize, value, extension);
                break;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An index word's bits 8-10, which the 68000 ignores, have no syntax, so a word with any of them set is not
    ///   exact.
    ///  </para>
    /// </remarks>
    public override bool IsExact(byte fieldClass, uint bits, ReadOnlySpan<byte> extension)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        return kind != M68000ExtensionCategory.Address
            || ModeBit(bits) is not (Indexed or ProgramIndexed)
            || (extension[0] & IgnoredIndexBits) == 0;
    }

    // A big-endian word, and two.
    private static ushort Word(ReadOnlySpan<byte> extension) => (ushort)((extension[0] << 8) | extension[1]);

    private static uint Long(ReadOnlySpan<byte> extension) =>
        ((uint)Word(extension) << 16) | (uint)((extension[2] << 8) | extension[3]);

    // A byte immediate is the low byte of its word.
    private static uint ImmediateValue(int operandSize, ReadOnlySpan<byte> extension) => operandSize switch
    {
        1 => extension[1],
        2 => Word(extension),
        _ => Long(extension)
    };

    // An immediate at its operation's size; a byte immediate whose word's high byte the 68000 ignores but is set
    // shows the whole word, so the text loses no byte.
    private static void AppendImmediate(
        Span<char> buffer,
        ref int length,
        int operandSize,
        uint value,
        ReadOnlySpan<byte> extension)
    {
        if (operandSize == 1 && extension[0] != 0)
        {
            AppendHex(buffer, ref length, Word(extension), 4);
            return;
        }

        AppendHex(buffer, ref length, value, operandSize == 1 ? 2 : operandSize == 2 ? 4 : 8);
    }

    // A brief extension word's index register and size, and the closing bracket: ,D1.W] or ,A2.L].
    private static void AppendIndex(Span<char> buffer, ref int length, byte high)
    {
        buffer[length++] = ',';
        AppendRegister(buffer, ref length, (high >> 4) & 15);
        buffer[length++] = '.';
        buffer[length++] = (high & 8) != 0 ? 'L' : 'W';
        buffer[length++] = ']';
    }

    // D0-D7 for 0-7, A0-A7 for 8-15.
    private static void AppendRegister(Span<char> buffer, ref int length, int register)
    {
        buffer[length++] = register < 8 ? 'D' : 'A';
        buffer[length++] = (char)('0' + (register & 7));
    }

    // Runs of registers as D0-D3, separated by slashes; a run never crosses from the data to the address registers.
    private static void AppendList(Span<char> buffer, ref int length, uint mask)
    {
        if (mask == 0)
        {
            buffer[length++] = '#';
            AppendHex(buffer, ref length, 0, 4);
            return;
        }

        bool first = true;
        int register = 0;
        while (register < 16)
        {
            if ((mask & (1u << register)) == 0)
            {
                register++;
                continue;
            }

            int last = register;
            while (last + 1 < 16 && (last + 1) % 8 != 0 && (mask & (1u << (last + 1))) != 0) { last++; }
            if (!first) { buffer[length++] = '/'; }
            AppendRegister(buffer, ref length, register);
            if (last != register)
            {
                buffer[length++] = '-';
                AppendRegister(buffer, ref length, last);
            }

            first = false;
            register = last + 1;
        }
    }

    // A predecrement list's word, A7 in bit 0 to D0 in bit 15, in the usual order, D0 in bit 0.
    private static uint Reverse(uint mask)
    {
        uint result = 0;
        for (int bit = 0; bit < 16; bit++)
        {
            if ((mask & (1u << bit)) != 0) { result |= 1u << (15 - bit); }
        }

        return result;
    }

    private static void AppendSigned(Span<char> buffer, ref int length, int value, int digits)
    {
        if (value < 0) { buffer[length++] = '-'; }
        AppendHex(buffer, ref length, (uint)Math.Abs(value), digits);
    }

    private static void AppendHex(Span<char> buffer, ref int length, uint value, int digits)
    {
        const string HexDigits = "0123456789ABCDEF";
        buffer[length++] = '$';
        for (int shift = (digits - 1) * 4; shift >= 0; shift -= 4)
        {
            buffer[length++] = HexDigits[(int)((value >> shift) & 15)];
        }
    }

    // The mode's bit in a category's mask; 0 for mode 7's registers 5-7, which no category allows.
    private static ushort ModeBit(uint bits)
    {
        uint mode = (bits >> 3) & 7;
        uint register = bits & 7;
        return mode < 7 ? (ushort)(1 << (int)mode) : register <= 4 ? (ushort)(AbsoluteShort << (int)register) : (ushort)0;
    }
}
