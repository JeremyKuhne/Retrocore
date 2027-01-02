// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Numerics;
using Retrocore.Isa;
using Text = Retrocore.Cpu.M68000.M68000OperandText;

namespace Retrocore.Cpu.M68030;

/// <summary>
///  Reads and writes the 68030's ext fields: effective addresses and the extension words they select, immediates,
///  branch displacements, register lists and the registers and other operands that second opcode words hold.
/// </summary>
/// <remarks>
///  <para>
///   Addresses have the 68000's modes (see <see cref="M68000ExtensionCodec"/>), with a 32-bit address space and two
///   extensions of the indexed modes, 6 and 7.3. The index of a brief extension word, as the 68000's, has a scale of 1,
///   2, 4 or 8. A full extension word, one with bit 8 set, has a base displacement of none, 16 or 32 bits, can leave
///   out the base or index register, and can read the address from memory first, before or after the index is added,
///   with an outer displacement of none, 16 or 32 bits to add to it (MC68030 User's Manual, 2.5 and table 2-2). One
///   with a reserved combination does not decode.
///  </para>
///  <para>
///   The address classes are the 68000's: <c>all</c>, <c>data</c>, <c>memory</c>, <c>control</c>, <c>alterable</c> and
///   their combinations, <c>movem-load</c>, and <c>data-except-immediate</c>. <c>bit-field</c> and
///   <c>bit-field-alterable</c> have a bit field's offset and width after the address's mode and register.
///  </para>
/// </remarks>
public sealed partial class M68030ExtensionCodec : ExtensionWordCodec
{
    private const int SizeShift = 6;
    private const byte ClassMask = (1 << SizeShift) - 1;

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

    private const ushort Program = ProgramDisplacement | ProgramIndexed;
    private const ushort Control = Indirect | Displacement | Indexed | AbsoluteShort | AbsoluteLong | Program;
    private const ushort Alterable = (Control & ~Program) | DataRegister | AddressRegister | Postincrement | Predecrement;
    private const ushort All = Alterable | Program | Immediate;

    private const int AddressDigits = 8;

    // An index's extension word (2.5). A brief word has a displacement in its low byte, and a full one the rest.
    private const int FullFormat = 1 << 8;
    private const int SuppressBase = 1 << 7;
    private const int SuppressIndex = 1 << 6;
    private const int BaseSizeShift = 4;
    private const int ReservedFullBit = 1 << 3;
    private const int Postindexed = 4;
    private const int IndexMask = 0xFE00;

    // The sizes of base and outer displacements.
    private const int NoDisplacement = 1;
    private const int WordDisplacement = 2;
    private const int LongDisplacement = 3;

    // A bit field's offset and width are six bits each, a register with the high one set.
    private const int FieldBits = 6;
    private const uint FieldRegister = 1 << (FieldBits - 1);
    private const uint FieldMask = (1 << FieldBits) - 1;

    // CAS2's first address register, above the two data registers' three bits each, and the fixed bits of its words.
    private const int PairAddressShift = 6;
    private const int PairFixedBits = 0x0E38;

    // The size of an operand in a real format is this and the format. Smaller ones are a byte, a word and a long word.
    private const int RealSize = 4;

    // A k-factor is seven bits, or with the bit above them set, a data register in the highest three.
    private const int FactorBits = 7;
    private const uint FactorRegister = 1 << FactorBits;
    private const int FactorRegisterShift = 4;

    // The classes by name; immediate, and one whose modes include an immediate, take a size, unless it is for a real
    // format, and the others none.
    private static readonly (string Name, M68030OperandKind Kind, ushort Modes)[] s_classes =
    [
        ("all", M68030OperandKind.Address, All),
        ("data", M68030OperandKind.Address, All & ~AddressRegister),
        ("memory", M68030OperandKind.Address, All & ~(DataRegister | AddressRegister)),
        ("control", M68030OperandKind.Address, Control),
        ("alterable", M68030OperandKind.Address, Alterable),
        ("data-alterable", M68030OperandKind.Address, Alterable & ~AddressRegister),
        ("memory-alterable", M68030OperandKind.Address, Alterable & ~(DataRegister | AddressRegister)),
        ("control-alterable", M68030OperandKind.Address, Control & Alterable),
        ("data-except-immediate", M68030OperandKind.Address, All & ~(AddressRegister | Immediate)),
        ("movem-load", M68030OperandKind.Address, Control | Postincrement),
        ("bit-field", M68030OperandKind.BitField, Control | DataRegister),
        ("bit-field-alterable", M68030OperandKind.BitField, (Control & Alterable) | DataRegister),
        ("immediate", M68030OperandKind.Immediate, 0),
        ("branch", M68030OperandKind.Branch, 0),
        ("branch-word", M68030OperandKind.BranchWord, 0),
        ("branch-long", M68030OperandKind.BranchLong, 0),
        ("displacement", M68030OperandKind.Displacement, 0),
        ("displacement-long", M68030OperandKind.DisplacementLong, 0),
        ("list", M68030OperandKind.List, 0),
        ("list-reversed", M68030OperandKind.ReversedList, 0),
        ("register", M68030OperandKind.Register, 0),
        ("register-pair", M68030OperandKind.RegisterPair, 0),
        ("two-registers", M68030OperandKind.TwoRegisters, 0),
        ("one-register", M68030OperandKind.OneRegister, 0),
        ("low-register", M68030OperandKind.LowRegister, 0),
        ("control-register", M68030OperandKind.ControlRegister, 0),
        ("mmu-register", M68030OperandKind.MmuRegister, 0),
        ("mmu-translation-register", M68030OperandKind.MmuTranslationRegister, 0),
        ("function-code", M68030OperandKind.FunctionCode, 0),
        ("table-level", M68030OperandKind.TableLevel, 0),
        ("compare-and-swap-pair", M68030OperandKind.CompareAndSwapPair, 0),
        ("memory-except-immediate", M68030OperandKind.Address, All & ~(DataRegister | AddressRegister | Immediate)),
        ("state-save", M68030OperandKind.Address, (Control & Alterable) | Predecrement),
        ("packed", M68030OperandKind.Packed, Alterable & ~(DataRegister | AddressRegister)),
        ("float-registers", M68030OperandKind.FloatRegisters, 0),
        ("float-control-register", M68030OperandKind.FloatControlRegister, 0),
        ("float-control-list", M68030OperandKind.FloatControlList, 0),
        ("float-control-constants", M68030OperandKind.FloatControlConstants, 0),
        ("float-list", M68030OperandKind.FloatList, 0),
        ("float-list-reversed", M68030OperandKind.ReversedFloatList, 0),
        ("data-single", M68030OperandKind.Address, All & ~AddressRegister),
        ("memory-double", M68030OperandKind.Address, All & ~(DataRegister | AddressRegister)),
        ("memory-extended", M68030OperandKind.Address, All & ~(DataRegister | AddressRegister)),
        ("memory-packed", M68030OperandKind.Address, All & ~(DataRegister | AddressRegister))
    ];

    // The last classes are those of the real formats, in the order of M68030RealFormat.
    private static readonly int s_firstRealClass = s_classes.Length - 4;

    private static int OperandSize(byte fieldClass)
    {
        int real = (fieldClass & ClassMask) - s_firstRealClass;
        return real >= 0 ? RealSize + real : fieldClass >> SizeShift;
    }

    // MOVEC's registers by the low twelve bits of its second word.
    private static readonly (string Name, uint Bits)[] s_controlRegisters =
    [
        ("SFC", 0x000),
        ("DFC", 0x001),
        ("CACR", 0x002),
        ("USP", 0x800),
        ("VBR", 0x801),
        ("CAAR", 0x802),
        ("MSP", 0x803),
        ("ISP", 0x804)
    ];

    // The floating-point control registers by their bits in a list, in the order of memory.
    private static readonly (string Name, uint Bits)[] s_floatControlRegisters =
    [
        ("FPCR", 4),
        ("FPSR", 2),
        ("FPIAR", 1)
    ];

    // PMOVE's registers by the high six bits of its second word.
    private const uint MmuStatusRegister = 0b011_000;
    private static readonly (string Name, uint Bits)[] s_mmuRegisters =
    [
        ("TT0", 0b000_010),
        ("TT1", 0b000_011),
        ("TC", 0b010_000),
        ("SRP", 0b010_010),
        ("CRP", 0b010_011),
        ("MMUSR", MmuStatusRegister)
    ];

    // A function code's five bits: 10 and a number, 01 and a data register, or one of two registers.
    private const uint FunctionCodeNumber = 0b10_000;
    private const uint FunctionCodeRegister = 0b01_000;
    private static readonly (string Name, uint Bits)[] s_functionCodeRegisters = [("SFC", 0), ("DFC", 1)];

    private M68030ExtensionCodec()
    {
    }

    /// <summary>
    ///  Gets the codec.
    /// </summary>
    public static M68030ExtensionCodec Instance { get; } = new();

    /// <inheritdoc/>
    public override int? RequiredAddressBits => 32;

    /// <inheritdoc/>
    public override bool TryGetClass(string name, out byte fieldClass)
    {
        ArgumentNullException.ThrowIfNull(name);
        fieldClass = 0;
        int size = 0;
        string known = name;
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
            known = name[..dot];
        }

        for (int index = 0; index < s_classes.Length; index++)
        {
            (string candidate, M68030OperandKind kind, ushort modes) = s_classes[index];
            if (candidate != known) { continue; }

            // A size is needed exactly where an immediate can be, unless the class is for a real format.
            bool sized = kind == M68030OperandKind.Immediate || ((modes & Immediate) != 0 && index < s_firstRealClass);
            if (sized != (size != 0)) { return false; }
            fieldClass = (byte)(index | (size << SizeShift));
            return true;
        }

        return false;
    }

    /// <inheritdoc/>
    public override bool IsValid(byte fieldClass, uint bits)
    {
        (_, M68030OperandKind kind, ushort modes) = s_classes[fieldClass & ClassMask];
        return kind switch
        {
            M68030OperandKind.Address => (modes & ModeBit(bits)) != 0,
            M68030OperandKind.BitField => (modes & AddressMode(kind, bits)) != 0
                && IsFieldPart(bits >> FieldBits)
                && IsFieldPart(bits),
            M68030OperandKind.Packed => (modes & AddressMode(kind, bits)) != 0
                && ((bits & FactorRegister) == 0 || (bits & ((1 << FactorRegisterShift) - 1)) == 0),
            // These displacements are the word and long branches' opcodes.
            M68030OperandKind.Branch => bits is not (0 or 0xFF),
            M68030OperandKind.TableLevel => bits != 0,
            M68030OperandKind.TwoRegisters => bits >> 3 != (bits & 7),
            M68030OperandKind.OneRegister => bits >> 3 == (bits & 7),
            M68030OperandKind.FloatControlRegister => BitOperations.PopCount(bits) == 1,
            M68030OperandKind.FloatControlList
                or M68030OperandKind.FloatControlConstants => BitOperations.PopCount(bits) > 1,
            M68030OperandKind.FloatList or M68030OperandKind.ReversedFloatList => bits != 0,
            M68030OperandKind.ControlRegister => NameOf(s_controlRegisters, bits) is not null,
            M68030OperandKind.MmuRegister => NameOf(s_mmuRegisters, bits) is not null,
            M68030OperandKind.MmuTranslationRegister => bits != MmuStatusRegister && NameOf(s_mmuRegisters, bits) is not null,
            M68030OperandKind.FunctionCode => bits < FunctionCodeNumber + 8 && (bits is < 2 or >= FunctionCodeRegister),
            _ => true
        };
    }

    // A register has only three bits, and the two between them and the high one are clear.
    private static bool IsFieldPart(uint part) => (part & FieldRegister) == 0 || (part & 0b011_000) == 0;

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        ushort mode = AddressMode(kind, bits);
        size = 0;
        if (mode is Indexed or ProgramIndexed)
        {
            if (extension.Length < 2 || !TryGetIndexSize(Text.Word(extension), out size)) { return false; }
        }
        else
        {
            size = FixedSize(kind, bits, mode, OperandSize(fieldClass));
            if (kind == M68030OperandKind.CompareAndSwapPair
                && extension.Length >= size
                && (Text.Word(extension) & PairFixedBits) != 0)
            {
                return false;
            }
        }

        return extension.Length >= size;
    }

    // The length of an operand whose own extension words don't say it.
    private static int FixedSize(M68030OperandKind kind, uint bits, ushort mode, int operandSize) => kind switch
    {
        M68030OperandKind.Immediate => operandSize == 3 ? 4 : 2,
        M68030OperandKind.BranchLong or M68030OperandKind.DisplacementLong => 4,
        M68030OperandKind.BranchWord
            or M68030OperandKind.Displacement
            or M68030OperandKind.List
            or M68030OperandKind.ReversedList
            or M68030OperandKind.CompareAndSwapPair => 2,
        M68030OperandKind.FloatControlConstants => 4 * BitOperations.PopCount(bits),
        _ => mode switch
        {
            Displacement or AbsoluteShort or ProgramDisplacement => 2,
            AbsoluteLong => 4,
            Immediate => operandSize >= RealSize
                ? M68030RealLiteral.Size((M68030RealFormat)(operandSize - RealSize))
                : operandSize == 3 ? 4 : 2,
            _ => 0
        }
    };

    // An index word's length with its displacements, unless it has a reserved combination.
    private static bool TryGetIndexSize(int word, out int size)
    {
        size = 2;
        if ((word & FullFormat) == 0) { return true; }
        int baseSize = (word >> BaseSizeShift) & 3;
        int indirection = word & 7;
        if ((word & ReservedFullBit) != 0
            || baseSize == 0
            || indirection == Postindexed
            || ((word & SuppressIndex) != 0 && indirection > Postindexed))
        {
            return false;
        }

        size += DisplacementBytes(baseSize) + DisplacementBytes(indirection & 3);
        return true;
    }

    private static int DisplacementBytes(int size) => size <= NoDisplacement ? 0 : (size - 1) * 2;

    /// <inheritdoc/>
    public override uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress)
    {
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        int operandSize = OperandSize(fieldClass);
        ushort mode = AddressMode(kind, bits);
        return unchecked(kind switch
        {
            M68030OperandKind.Immediate => Text.ImmediateValue(operandSize, extension),
            M68030OperandKind.Branch => extensionAddress + (uint)(sbyte)bits,
            M68030OperandKind.BranchWord => extensionAddress + (uint)(short)Text.Word(extension),
            M68030OperandKind.BranchLong => extensionAddress + Text.Long(extension),
            M68030OperandKind.Displacement => (uint)(short)Text.Word(extension),
            M68030OperandKind.DisplacementLong => Text.Long(extension),
            M68030OperandKind.List => Text.Word(extension),
            M68030OperandKind.ReversedList => Text.Reverse(Text.Word(extension)),
            _ => mode switch
            {
                AbsoluteShort => (uint)(short)Text.Word(extension),
                AbsoluteLong => Text.Long(extension),
                ProgramDisplacement => extensionAddress + (uint)(short)Text.Word(extension),
                ProgramIndexed => BaseDisplacement(extension)
                    + (Text.Word(extension) is var word && (word & FullFormat) != 0 && (word & SuppressBase) != 0 ? 0 : extensionAddress),
                Immediate when operandSize >= RealSize => Text.Long(extension),
                Immediate => Text.ImmediateValue(operandSize, extension),
                _ => bits
            }
        });
    }

    // An index word's base displacement, sign-extended.
    private static uint BaseDisplacement(ReadOnlySpan<byte> extension)
    {
        int word = Text.Word(extension);
        return (word & FullFormat) == 0
            ? unchecked((uint)(sbyte)extension[1])
            : DisplacementValue(extension[2..], (word >> BaseSizeShift) & 3);
    }

    private static uint DisplacementValue(ReadOnlySpan<byte> bytes, int size) => size switch
    {
        WordDisplacement => unchecked((uint)(short)Text.Word(bytes)),
        LongDisplacement => Text.Long(bytes),
        _ => 0
    };

    /// <inheritdoc/>
    public override ExtensionReference GetReference(byte fieldClass, uint bits)
    {
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        return kind switch
        {
            M68030OperandKind.Branch or M68030OperandKind.BranchWord or M68030OperandKind.BranchLong => ExtensionReference.Target,
            _ => AddressMode(kind, bits) switch
            {
                // An indexed address depends on a register, so only the displacement alone is a static target.
                ProgramDisplacement => ExtensionReference.Target,
                AbsoluteShort or AbsoluteLong => ExtensionReference.Address,
                _ => ExtensionReference.None
            }
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 68000's operands are as its codec writes them, with eight digits to an address, and an index has its scale
    ///   after it, as <c>[$08,A0,D1.L*4]</c>. An address with a full extension word gives the size of its base
    ///   displacement, as <c>[$0008.W,A0,D1.W]</c>, or has none, as <c>[A0,D1.W]</c>. Memory indirection is a second
    ///   pair of brackets, around what is added before the address is read: <c>[[$0008.W,A0,D1.W],$0004.W]</c> or
    ///   <c>[[$0008.W,A0],D1.W,$0004.W]</c>. A register that the word leaves out has a <c>Z</c> before its name, as
    ///   Motorola writes it; with memory indirection, <c>ZA0</c> shows only in
    ///   brackets that would be empty, as <c>[[ZA0],D1.W]</c>, and <c>ZD0.W</c> never.
    ///  </para>
    ///  <para>
    ///   A bit field is <c>{offset:width}</c> after its address, a pair of registers <c>D0:D1</c>, and a function code
    ///   a number, as <c>#5</c>, or a register. CAS2's operands are one: <c>D0:D1,D2:D3,[A0]:[A1]</c>.
    ///  </para>
    ///  <para>
    ///   A packed decimal number's k-factor is <c>{17}</c> or <c>{D1}</c> after its address. An immediate operand of a
    ///   real format is its bits, as <c>#$3F800000</c> for 1 in single precision. An operation from a floating-point
    ///   register and back to it names it once, as <c>FABS.X FP0</c>.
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
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        int operandSize = OperandSize(fieldClass);
        uint value = Decode(fieldClass, bits, extension, extensionAddress);
        switch (kind)
        {
            case M68030OperandKind.Address:
                FormatAddress(bits, operandSize, value, extension, buffer, ref length);
                break;
            case M68030OperandKind.BitField:
                FormatAddress(bits >> (2 * FieldBits), operandSize, value, extension, buffer, ref length);
                buffer[length++] = '{';
                AppendFieldPart(buffer, ref length, (bits >> FieldBits) & FieldMask, zero: 0);
                buffer[length++] = ':';
                AppendFieldPart(buffer, ref length, bits & FieldMask, zero: 32);
                buffer[length++] = '}';
                break;
            case M68030OperandKind.Packed:
                FormatAddress(bits >> QualifierBits(kind), operandSize, value, extension, buffer, ref length);
                buffer[length++] = '{';
                if ((bits & FactorRegister) != 0)
                {
                    Text.AppendRegister(buffer, ref length, (int)(bits >> FactorRegisterShift) & 7);
                }
                else
                {
                    AppendFactor(buffer, ref length, (int)(bits << (32 - FactorBits)) >> (32 - FactorBits));
                }

                buffer[length++] = '}';
                break;
            case M68030OperandKind.Immediate:
                Text.AppendImmediate(buffer, ref length, operandSize, value, extension);
                break;
            case M68030OperandKind.FloatRegisters:
                AppendFloatRegister(buffer, ref length, (int)bits >> 3);
                if (bits >> 3 != (bits & 7))
                {
                    buffer[length++] = ',';
                    AppendFloatRegister(buffer, ref length, (int)bits & 7);
                }

                break;
            case M68030OperandKind.FloatControlRegister or M68030OperandKind.FloatControlList:
                AppendFloatControlList(buffer, ref length, bits);
                break;
            case M68030OperandKind.FloatControlConstants:
                for (int offset = 0; offset < 4 * BitOperations.PopCount(bits); offset += 4)
                {
                    buffer[length++] = '#';
                    Text.AppendHex(buffer, ref length, Text.Long(extension[offset..]), 8);
                    buffer[length++] = ',';
                }

                AppendFloatControlList(buffer, ref length, bits);
                break;
            case M68030OperandKind.FloatList or M68030OperandKind.ReversedFloatList:
                AppendFloatList(buffer, ref length, kind == M68030OperandKind.FloatList ? ReverseByte(bits) : bits);
                break;
            case M68030OperandKind.Displacement:
                Text.AppendSigned(buffer, ref length, (int)value, 4);
                break;
            case M68030OperandKind.DisplacementLong:
                Text.AppendSigned(buffer, ref length, (int)value, 8);
                break;
            case M68030OperandKind.Branch or M68030OperandKind.BranchWord or M68030OperandKind.BranchLong:
                Text.AppendHex(buffer, ref length, value, AddressDigits);
                break;
            case M68030OperandKind.List or M68030OperandKind.ReversedList:
                Text.AppendList(buffer, ref length, value);
                break;
            case M68030OperandKind.Register:
                Text.AppendRegister(buffer, ref length, (int)bits);
                break;
            case M68030OperandKind.RegisterPair or M68030OperandKind.TwoRegisters:
                AppendPair(buffer, ref length, bits >> 3, bits & 7);
                break;
            case M68030OperandKind.OneRegister or M68030OperandKind.LowRegister:
                Text.AppendRegister(buffer, ref length, (int)(bits & 7));
                break;
            case M68030OperandKind.ControlRegister:
                Append(buffer, ref length, NameOf(s_controlRegisters, bits));
                break;
            case M68030OperandKind.MmuRegister or M68030OperandKind.MmuTranslationRegister:
                Append(buffer, ref length, NameOf(s_mmuRegisters, bits));
                break;
            case M68030OperandKind.FunctionCode:
                if (NameOf(s_functionCodeRegisters, bits) is { } name)
                {
                    Append(buffer, ref length, name);
                }
                else if (bits >= FunctionCodeNumber)
                {
                    buffer[length++] = '#';
                    buffer[length++] = (char)('0' + (bits & 7));
                }
                else
                {
                    Text.AppendRegister(buffer, ref length, (int)(bits & 7));
                }

                break;
            case M68030OperandKind.TableLevel:
                buffer[length++] = (char)('0' + bits);
                break;
            case M68030OperandKind.CompareAndSwapPair:
                uint second = Text.Word(extension);
                AppendPair(buffer, ref length, bits & 7, second & 7);
                buffer[length++] = ',';
                AppendPair(buffer, ref length, (bits >> 3) & 7, (second >> 6) & 7);
                buffer[length++] = ',';
                AppendIndirect(buffer, ref length, (int)(bits >> PairAddressShift));
                buffer[length++] = ':';
                AppendIndirect(buffer, ref length, (int)(second >> 12));
                break;
        }
    }

    private static void FormatAddress(
        uint bits,
        int operandSize,
        uint value,
        ReadOnlySpan<byte> extension,
        Span<char> buffer,
        ref int length)
    {
        int register = (int)(bits & 7);
        switch (ModeBit(bits))
        {
            case DataRegister:
                Text.AppendRegister(buffer, ref length, register);
                break;
            case AddressRegister:
                Text.AppendRegister(buffer, ref length, register + 8);
                break;
            case Indirect:
                AppendIndirect(buffer, ref length, register + 8);
                break;
            case Postincrement:
                AppendIndirect(buffer, ref length, register + 8);
                buffer[length++] = '+';
                break;
            case Predecrement:
                buffer[length++] = '-';
                AppendIndirect(buffer, ref length, register + 8);
                break;
            case Displacement:
                buffer[length++] = '[';
                Text.AppendSigned(buffer, ref length, (short)Text.Word(extension), 4);
                buffer[length++] = ',';
                Text.AppendRegister(buffer, ref length, register + 8);
                buffer[length++] = ']';
                break;
            case AbsoluteShort:
                buffer[length++] = '[';
                Text.AppendHex(buffer, ref length, Text.Word(extension), 4);
                Append(buffer, ref length, "].W");
                break;
            case AbsoluteLong:
                buffer[length++] = '[';
                Text.AppendHex(buffer, ref length, value, AddressDigits);
                buffer[length++] = ']';
                break;
            case ProgramDisplacement:
                buffer[length++] = '[';
                Text.AppendHex(buffer, ref length, value, AddressDigits);
                Append(buffer, ref length, ",PC]");
                break;
            case Indexed:
                FormatIndexed(register + 8, value, extension, buffer, ref length);
                break;
            case ProgramIndexed:
                FormatIndexed(ProgramCounter, value, extension, buffer, ref length);
                break;
            default:
                buffer[length++] = '#';
                if (operandSize < RealSize)
                {
                    Text.AppendImmediate(buffer, ref length, operandSize, value, extension);
                    break;
                }

                // The bits of a real number, which another number could be written the same as.
                int size = M68030RealLiteral.Size((M68030RealFormat)(operandSize - RealSize));
                buffer[length++] = '$';
                Convert.TryToHexString(extension[..size], buffer[length..], out int written);
                length += written;
                break;
        }
    }

    private static void AppendFloatControlList(Span<char> buffer, ref int length, uint bits)
    {
        bool isFirst = true;
        foreach ((string register, uint bit) in s_floatControlRegisters)
        {
            if ((bits & bit) == 0) { continue; }
            if (!isFirst) { buffer[length++] = '/'; }
            Append(buffer, ref length, register);
            isFirst = false;
        }
    }

    // A list of floating-point registers, FP0 in bit 0, as FP0-FP3/FP7.
    private static void AppendFloatList(Span<char> buffer, ref int length, uint mask)
    {
        bool isFirst = true;
        for (int register = 0; register < 8; register++)
        {
            if ((mask & (1u << register)) == 0) { continue; }
            if (!isFirst) { buffer[length++] = '/'; }
            AppendFloatRegister(buffer, ref length, register);
            int last = register;
            while ((mask & (1u << (last + 1))) != 0) { last++; }
            if (last != register)
            {
                buffer[length++] = '-';
                AppendFloatRegister(buffer, ref length, last);
            }

            isFirst = false;
            register = last;
        }
    }

    private static void AppendFloatRegister(Span<char> buffer, ref int length, int register)
    {
        Append(buffer, ref length, "FP");
        buffer[length++] = (char)('0' + register);
    }

    private static uint ReverseByte(uint bits) => Text.Reverse(bits) >> 8;

    // A k-factor in decimal, -64 to 63.
    private static void AppendFactor(Span<char> buffer, ref int length, int factor)
    {
        factor.TryFormat(buffer[length..], out int written, provider: CultureInfo.InvariantCulture);
        length += written;
    }

    // An address with an index word; value is what its base displacement reaches where its base is the PC.
    private static void FormatIndexed(int register, uint value, ReadOnlySpan<byte> extension, Span<char> buffer, ref int length)
    {
        int word = Text.Word(extension);
        bool program = register == ProgramCounter;
        if ((word & FullFormat) == 0)
        {
            buffer[length++] = '[';
            if (program)
            {
                Text.AppendHex(buffer, ref length, value, AddressDigits);
            }
            else
            {
                Text.AppendSigned(buffer, ref length, (sbyte)extension[1], 2);
            }

            buffer[length++] = ',';
            AppendBase(buffer, ref length, register);
            buffer[length++] = ',';
            AppendIndex(buffer, ref length, word);
            buffer[length++] = ']';
            return;
        }

        int baseSize = (word >> BaseSizeShift) & 3;
        int indirection = word & 7;
        bool noBase = (word & SuppressBase) != 0;
        bool noIndex = (word & SuppressIndex) != 0;
        Append(buffer, ref length, indirection == 0 ? "[" : "[[");
        int start = length;
        if (baseSize != NoDisplacement)
        {
            uint displacement = BaseDisplacement(extension);
            if (program && !noBase)
            {
                // The target, which a PC-relative address gives, whatever its displacement's size
                Text.AppendHex(buffer, ref length, value, AddressDigits);
            }
            else if (noBase && baseSize == LongDisplacement)
            {
                // An address, and not a distance from one
                Text.AppendHex(buffer, ref length, displacement, AddressDigits);
            }
            else
            {
                Text.AppendSigned(buffer, ref length, (int)displacement, baseSize == WordDisplacement ? 4 : 8);
            }

            Append(buffer, ref length, baseSize == WordDisplacement ? ".W" : ".L");
        }

        // A register that the word leaves out needs no text either where its field is 0 and the address can't be taken
        // for another: with memory indirection, unless the inner brackets would have nothing in them.
        bool showsIndex = !noIndex || indirection == 0 || (word & IndexMask) != 0;
        bool postindexed = indirection > Postindexed;
        bool isEmpty = length == start && (postindexed || !showsIndex);
        if (!noBase || indirection == 0 || register != FirstAddressRegister || isEmpty)
        {
            if (length != start) { buffer[length++] = ','; }
            if (noBase) { buffer[length++] = 'Z'; }
            AppendBase(buffer, ref length, register);
        }

        if (postindexed) { buffer[length++] = ']'; }
        if (showsIndex)
        {
            if (length != start) { buffer[length++] = ','; }
            if (noIndex) { buffer[length++] = 'Z'; }
            AppendIndex(buffer, ref length, word);
        }

        if (indirection != 0)
        {
            if (!postindexed) { buffer[length++] = ']'; }
            int outerSize = indirection & 3;
            if (outerSize != NoDisplacement)
            {
                buffer[length++] = ',';
                uint outer = DisplacementValue(extension[(2 + DisplacementBytes(baseSize))..], outerSize);
                Text.AppendSigned(buffer, ref length, (int)outer, outerSize == WordDisplacement ? 4 : 8);
                Append(buffer, ref length, outerSize == WordDisplacement ? ".W" : ".L");
            }
        }

        buffer[length++] = ']';
    }

    // The base registers of indexed addresses: A0-A7 as 8-15, and the PC.
    private const int FirstAddressRegister = 8;
    private const int ProgramCounter = 16;

    private static void AppendBase(Span<char> buffer, ref int length, int register)
    {
        if (register == ProgramCounter)
        {
            Append(buffer, ref length, "PC");
        }
        else
        {
            Text.AppendRegister(buffer, ref length, register);
        }
    }

    // An index word's register, size and scale, as D1.W or A2.L*4.
    private static void AppendIndex(Span<char> buffer, ref int length, int word)
    {
        Text.AppendRegister(buffer, ref length, word >> 12);
        Append(buffer, ref length, (word & LongIndex) != 0 ? ".L" : ".W");
        int scale = (word >> ScaleShift) & 3;
        if (scale != 0)
        {
            buffer[length++] = '*';
            buffer[length++] = (char)('0' + (1 << scale));
        }
    }

    private static void AppendIndirect(Span<char> buffer, ref int length, int register)
    {
        buffer[length++] = '[';
        Text.AppendRegister(buffer, ref length, register);
        buffer[length++] = ']';
    }

    private static void AppendPair(Span<char> buffer, ref int length, uint first, uint second)
    {
        Text.AppendRegister(buffer, ref length, (int)first);
        buffer[length++] = ':';
        Text.AppendRegister(buffer, ref length, (int)second);
    }

    // A bit field's offset or width: a register, or a number in decimal.
    private static void AppendFieldPart(Span<char> buffer, ref int length, uint part, uint zero)
    {
        if ((part & FieldRegister) != 0)
        {
            Text.AppendRegister(buffer, ref length, (int)(part & 7));
            return;
        }

        uint number = part == 0 ? zero : part;
        if (number >= 10) { buffer[length++] = (char)('0' + number / 10); }
        buffer[length++] = (char)('0' + number % 10);
    }

    private static void Append(Span<char> buffer, ref int length, ReadOnlySpan<char> text)
    {
        text.CopyTo(buffer[length..]);
        length += text.Length;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A 32-bit product's second word can name a register for the high half that it doesn't use, which has no syntax.
    ///  </para>
    /// </remarks>
    public override bool IsExact(byte fieldClass, uint bits, ReadOnlySpan<byte> extension) =>
        s_classes[fieldClass & ClassMask].Kind != M68030OperandKind.LowRegister || bits < 8;

    private static string? NameOf((string Name, uint Bits)[] registers, uint bits)
    {
        foreach ((string name, uint known) in registers)
        {
            if (known == bits) { return name; }
        }

        return null;
    }

    // The mode's bit of an operand that is an address, or 0 for another.
    private static ushort AddressMode(M68030OperandKind kind, uint bits) => kind switch
    {
        M68030OperandKind.Address
            or M68030OperandKind.BitField
            or M68030OperandKind.Packed => ModeBit(bits >> QualifierBits(kind)),
        _ => 0
    };

    // The bits after an address's mode and register that hold what it is qualified by.
    private static int QualifierBits(M68030OperandKind kind) => kind switch
    {
        M68030OperandKind.BitField => 2 * FieldBits,
        M68030OperandKind.Packed => FactorBits + 1,
        _ => 0
    };

    // The mode's bit in a class's mask; 0 for mode 7's registers 5-7, which no class allows.
    private static ushort ModeBit(uint bits)
    {
        uint mode = (bits >> 3) & 7;
        uint register = bits & 7;
        return mode < 7 ? (ushort)(1 << (int)mode) : register <= 4 ? (ushort)(AbsoluteShort << (int)register) : (ushort)0;
    }
}
