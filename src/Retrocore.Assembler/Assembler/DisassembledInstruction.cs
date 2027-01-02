// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  An owned, allocation-free decoded instruction. A default value is not a decoded instruction.
/// </summary>
/// <remarks>
///  <para>
///   Encoded operands describe static values, bases or pointers, not register-dependent effective addresses.
///   Formatting is a readable view and can hide opcode aliases; use <see cref="DisassemblyResult.ExportSource"/>
///   when source must reproduce the exact original bytes.
///  </para>
/// </remarks>
public readonly struct DisassembledInstruction
{
    // An instruction is at most 22 bytes. A GPL MOVE whose count, destination and source are each in form V,
    // four bytes, takes thirteen (GPL Programmer's Guide, Table 3.2, format 9), a 68000's at most ten, and a 68030's
    // at most 22: a MOVE of two full-format addresses (MC68030 User's Manual, 2.5). Bytes 0-3 are in _low, 4-7 in
    // _middle, 8-11 in _high, 12-15 in _fourth, 16-19 in _fifth and 20-21 in _top, each first byte in the low eight
    // bits.
    private readonly uint _low;
    private readonly uint _middle;
    private readonly uint _high;
    private readonly uint _fourth;
    private readonly uint _fifth;
    private readonly ushort _top;
    private readonly ushort _set;
    private readonly ushort _encoding;
    private readonly byte _size;

    /// <summary>
    ///  The most bytes an instruction takes.
    /// </summary>
    public const int MaximumSize = 22;

    /// <summary>
    ///  The most bytes a postbyte field and the bytes it selects take, in an MC6809 instruction of at most five bytes.
    /// </summary>
    internal const int MaximumPostbyteField = 4;

    /// <summary>
    ///  Creates a complete, validated decoding.
    /// </summary>
    /// <param name="address">The instruction address.</param>
    /// <param name="set">The <see cref="InstructionSet.Handle"/> of the set that decoded it.</param>
    /// <param name="encoding">The encoding's ID in that set.</param>
    /// <param name="bytes">The original bytes, at least <paramref name="size"/> of them.</param>
    /// <param name="size">The complete encoding length, at most <see cref="MaximumSize"/>.</param>
    internal DisassembledInstruction(uint address, ushort set, ushort encoding, ReadOnlySpan<byte> bytes, int size)
    {
        Address = address;
        _set = set;
        _encoding = encoding;
        _size = (byte)size;
        _low = Pack(bytes, 0, size);
        _middle = size > 4 ? Pack(bytes, 4, size) : 0;
        _high = size > 8 ? Pack(bytes, 8, size) : 0;
        _fourth = size > 12 ? Pack(bytes, 12, size) : 0;
        _fifth = size > 16 ? Pack(bytes, 16, size) : 0;
        _top = size > 20 ? (ushort)Pack(bytes, 20, size) : (ushort)0;
    }

    /// <summary>
    ///  Gets the instruction's address.
    /// </summary>
    public uint Address { get; }

    /// <summary>
    ///  Gets the instruction set that decoded it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The value holds the set's handle rather than a reference, so it stays unmanaged and can live in
    ///   stack-allocated buffers.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException">The value is default, not a decoded instruction.</exception>
    public InstructionSet InstructionSet => InstructionSet.FromHandle(_set);

    /// <summary>
    ///  Gets the encoding's ID in <see cref="InstructionSet"/>.
    /// </summary>
    public int EncodingId => _encoding;

    /// <summary>
    ///  Gets the encoding: mnemonic, form and opcode.
    /// </summary>
    public IsaEncoding Encoding => InstructionSet.GetEncoding(_encoding);

    /// <summary>
    ///  Gets the registers and flags the instruction reads and writes, and what it does to the stack, where its
    ///  description gives them (<see cref="InstructionSet.HasEffects"/>), with those its postbyte names.
    /// </summary>
    public InstructionEffects Effects
    {
        get
        {
            InstructionSet set = InstructionSet;
            ref readonly InstructionEffects effects = ref set.Effects(_encoding);
            return effects.DependsOnPostbyte
                ? set.Effects(_encoding, GetByte(PostbyteOffset(Form)))
                : effects;
        }
    }

    /// <summary>
    ///  Gets the operand form.
    /// </summary>
    public OperandForm Form
    {
        get
        {
            InstructionSet set = InstructionSet;
            return set.GetForm(set.GetEncoding(_encoding).Form);
        }
    }

    /// <summary>
    ///  Gets the encoded byte count, or zero for a default value.
    /// </summary>
    public int Size => _size;

    /// <summary>
    ///  Gets the mnemonic, including a numbered bit-operation suffix when applicable.
    /// </summary>
    public string Mnemonic => InstructionSet.MnemonicName(Encoding.Mnemonic);

    /// <summary>
    ///  Gets the instruction's name without a bit suffix, such as <c>BBR</c> for <c>BBR3</c>.
    /// </summary>
    public string InstructionName => InstructionSet.InstructionName(Encoding.Mnemonic);

    /// <summary>
    ///  Gets the operand's main field, <see cref="OperandForm.AddressField"/>: the immediate value, encoded address,
    ///  base address or indirect pointer.
    /// </summary>
    public uint Operand
    {
        get
        {
            OperandForm form = Form;
            return form.FieldCount == 0 ? 0 : Field(form.AddressField);
        }
    }

    /// <summary>
    ///  Gets the zero-page address tested by a bit branch.
    /// </summary>
    public byte ZeroPageOperand => (byte)Operand;

    /// <summary>
    ///  Gets the statically described control-flow effect.
    /// </summary>
    public DisassemblyFlow Flow
    {
        get
        {
            // A jump through a postbyte that names its target directly, such as JMP Label,PCR, is a direct jump.
            DisassemblyFlow flow = (DisassemblyFlow)InstructionSet.Flow(_encoding);
            return flow == DisassemblyFlow.IndirectJump && PostbyteReference == PostbyteReference.Target
                ? DisassemblyFlow.Jump
                : flow;
        }
    }

    /// <summary>
    ///  Gets the PC-relative address before applying a form's bank qualification, or the address a postbyte field
    ///  holds, as the direct-page one of the HD6309's <c>LDBT</c>. It can name an indirect pointer rather than a
    ///  control-flow target. Relative fields wrap at the set's PC width; codecs supply
    ///  their own arithmetic. Use <see cref="DirectTarget"/> for a known control-flow address.
    /// </summary>
    public uint? RelativeTarget => GetRelativeTarget();

    /// <summary>
    ///  Gets what the instruction's postbyte field refers to, or <see cref="PostbyteReference.None"/> when its
    ///  form has no postbyte field.
    /// </summary>
    public PostbyteReference PostbyteReference
    {
        get
        {
            OperandForm form = Form;
            if (!form.HasPostbyte) { return PostbyteReference.None; }
            Span<byte> buffer = stackalloc byte[MaximumPostbyteField];
            PostbyteReference reference = Postbytes.GetReference(form.Field(form.AddressField), PostbyteBytes(buffer));
            return form.Role == OperandRole.Pointer && reference != PostbyteReference.None
                ? PostbyteReference.Pointer : reference;
        }
    }

    /// <summary>
    ///  Gets a direct branch, jump or call target, including one the opcode implies, such as the 8085's
    ///  <c>RSTV</c> to <c>$40</c>; the target is normalized to the CPU address bus. Indirect pointers are never resolved.
    /// </summary>
    public uint? DirectTarget => GetDirectTarget(out _);

    /// <summary>
    ///  Gets whether this is an undocumented encoding, such as an NMOS 6502's illegal opcodes and alternate
    ///  NOP/SBC encodings.
    /// </summary>
    public bool IsUndocumented => Encoding.Undocumented;

    /// <summary>
    ///  Gets an original encoding byte without retaining caller-owned storage.
    /// </summary>
    /// <param name="index">The zero-based encoding-byte index.</param>
    /// <returns>The byte.</returns>
    public byte GetByte(int index) => (uint)index >= (uint)Size
        ? throw new ArgumentOutOfRangeException(nameof(index))
        : (byte)(Quad(index >> 2) >> ((index & 3) * InstructionEncoding.BitsPerByte));

    // The four bytes from index 4 * quad, as packed.
    private uint Quad(int quad) => quad switch
    {
        0 => _low,
        1 => _middle,
        2 => _high,
        3 => _fourth,
        4 => _fifth,
        _ => _top
    };

    // Up to four bytes from a start, first byte in the low eight bits.
    private static uint Pack(ReadOnlySpan<byte> bytes, int start, int size)
    {
        uint value = 0;
        int limit = Math.Min(size, start + sizeof(uint));
        for (int index = start; index < limit; index++)
        {
            value |= (uint)bytes[index] << ((index - start) * InstructionEncoding.BitsPerByte);
        }

        return value;
    }

    /// <summary>
    ///  Gets an operand field's value; a relative field's value is its target address.
    /// </summary>
    /// <param name="index">The field index in <see cref="Form"/>.</param>
    /// <returns>
    ///  The value; a <see cref="OperandFieldKind.Displacement8"/> field's is sign-extended to 16 bits, and a relative
    ///  target wraps at the set's PC width. An ext field's is its codec's value, with an address wrapped at the
    ///  set's address width.
    /// </returns>
    public uint Field(int index)
    {
        InstructionSet set = InstructionSet;
        IsaEncoding encoding = set.GetEncoding(_encoding);
        OperandForm form = set.GetForm(encoding.Form);
        if (set.HasOpcodePatterns) { return PatternField(set, index, form.Field(index)); }
        int offset = encoding.OpcodeBytesBeforeOperands + form.FieldOffset(index);
        return form.Field(index) switch
        {
            OperandFieldKind.BitNumber or OperandFieldKind.HighBitNumber =>
                (uint)((LastOpcodeByte(encoding, form) >> form.OpcodeFieldShift) & 7),
            OperandFieldKind.Restart or OperandFieldKind.RestartNumber => (uint)(LastOpcodeByte(encoding, form) & 0x38),
            var kind when OperandForm.IsPostbyte(kind) => PostbyteField(kind),
            var kind => ReadFieldBytes(set, kind, offset)
        };
    }

    /// <summary>
    ///  Gets an ext field's reference, or <see cref="ExtensionReference.None"/> for any other field.
    /// </summary>
    /// <param name="index">The field index in <see cref="Form"/>.</param>
    /// <returns>What the field's value refers to.</returns>
    public ExtensionReference GetExtensionReference(int index)
    {
        InstructionSet set = InstructionSet;
        if (!set.HasOpcodePatterns
            || Form.Field(index) != OperandFieldKind.Extended
            || set.Extensions is not { } codec)
        {
            return ExtensionReference.None;
        }

        return codec.GetReference(set.ExtendedFieldClass(_encoding, index), OpcodeBits(set, index));
    }

    /// <summary>
    ///  Copies an ext field's extension words, the field's address and its class, to format it.
    /// </summary>
    /// <param name="index">The field index in <see cref="Form"/>, of an ext field.</param>
    /// <param name="buffer">At least <see cref="MaximumSize"/> bytes.</param>
    /// <param name="extensionAddress">Receives the address of the field's first extension word.</param>
    /// <param name="fieldClass">Receives the field's class.</param>
    /// <param name="bits">Receives the field's opcode bits.</param>
    /// <returns>The field's extension words.</returns>
    internal ReadOnlySpan<byte> ExtensionBytes(
        int index,
        Span<byte> buffer,
        out uint extensionAddress,
        out byte fieldClass,
        out uint bits)
    {
        InstructionSet set = InstructionSet;
        ReadOnlySpan<byte> bytes = CopyBytes(buffer);
        set.TryGetFieldBytes(_encoding, index, bytes, out int offset, out int size);
        extensionAddress = Address + (uint)offset;
        fieldClass = set.ExtendedFieldClass(_encoding, index);
        bits = OpcodeBits(set, index);
        return bytes.Slice(offset, size);
    }

    // The first ext field that refers to an address of a kind, or -1.
    private int ExtendedField(OperandForm form, ExtensionReference reference, int firstField)
    {
        for (int index = firstField; index < form.FieldCount; index++)
        {
            if (GetExtensionReference(index) == reference) { return index; }
        }

        return -1;
    }

    // A field of a set whose opcodes are bit patterns: a number in the opcode word, an ext field's value (an address
    // wrapped at the set's width), or an operand after the opcode word and the extension words before it.
    private uint PatternField(InstructionSet set, int index, OperandFieldKind kind)
    {
        if (kind is OperandFieldKind.OpcodeBits or OperandFieldKind.SignedOpcodeBits or OperandFieldKind.QuickOpcodeBits)
        {
            return unchecked((uint)set.OpcodeFieldValue(_encoding, index, OpcodeWord(set)));
        }

        if (kind == OperandFieldKind.Extended)
        {
            if (set.Extensions is not { } codec) { return OpcodeBits(set, index); }
            Span<byte> buffer = stackalloc byte[MaximumSize];
            ReadOnlySpan<byte> extension = ExtensionBytes(index, buffer, out uint address, out byte fieldClass, out uint bits);
            uint value = codec.Decode(fieldClass, bits, extension, address);
            return codec.GetReference(fieldClass, bits) == ExtensionReference.None ? value : value & set.AddressMask;
        }

        Span<byte> copy = stackalloc byte[MaximumSize];
        set.TryGetFieldBytes(_encoding, index, CopyBytes(copy), out int offset, out _);
        return ReadFieldBytes(set, kind, offset);
    }

    private uint ReadFieldBytes(InstructionSet set, OperandFieldKind kind, int offset) => kind switch
    {
        OperandFieldKind.Byte or OperandFieldKind.Signature => GetByte(offset),
        OperandFieldKind.ImmediateM or OperandFieldKind.ImmediateX => Size - offset == 1 ? GetByte(offset) : Word(set, offset),
        OperandFieldKind.Long => Long(set, offset),
        OperandFieldKind.DoubleWord => set.Endianness == Endianness.Big
            ? ((uint)Word(set, offset) << 16) | Word(set, offset + 2)
            : ((uint)Word(set, offset + 2) << 16) | Word(set, offset),
        OperandFieldKind.Relative8 => RelativeAddress(set, (sbyte)GetByte(offset)),
        OperandFieldKind.Relative16 => RelativeAddress(set, (short)Word(set, offset)),
        OperandFieldKind.SpecialPage => InstructionEncoding.SpecialPage(Address) | GetByte(offset),
        OperandFieldKind.Displacement8 => unchecked((ushort)(sbyte)GetByte(offset)),
        _ => Word(set, offset)
    };

    private uint RelativeAddress(InstructionSet set, int displacement) =>
        InProgramBank(set, unchecked(Address + (uint)Size + (uint)displacement));

    private uint InProgramBank(InstructionSet set, uint offset)
    {
        uint mask = ProgramCounterMask(set);
        return (Address & ~mask) | (offset & mask);
    }

    private static uint ProgramCounterMask(InstructionSet set) => uint.MaxValue >> (32 - set.PcWrapBits);

    /// <summary>
    ///  Gets the leading memory base or pointer cell, even when the effective address is indexed.
    /// </summary>
    /// <returns>The address if known, or null if the field is not an address or needs CPU state.</returns>
    internal uint? MemoryOperandAddress()
    {
        OperandForm form = Form;
        if (!form.HasAddressOperand || form.IsRegisterRelative) { return null; }
        bool pointer = form.Role == OperandRole.Pointer;
        if (!pointer && form.Role != OperandRole.Memory && Flow != DisassemblyFlow.IndirectJump) { return null; }

        IsaBankSource bank = pointer ? form.PointerBank : form.AddressBank;
        InstructionSet set = InstructionSet;
        if (form.IsBankQualified
            && (set.PcWrapBits == set.AddressBits
                ? form.RelativeField != 0 || bank != IsaBankSource.Program
                : bank == IsaBankSource.None))
        {
            return null;
        }

        return BankedFieldAddress(form.AddressField, bank);
    }

    /// <summary>
    ///  Applies a declared bank source to a plain address-bearing operand field.
    /// </summary>
    /// <param name="index">The operand field.</param>
    /// <param name="bank">The declared bank source.</param>
    /// <returns>The static address, if known.</returns>
    internal uint? BankedFieldAddress(int index, IsaBankSource bank)
    {
        InstructionSet set = InstructionSet;
        uint value = Field(index);
        OperandFieldKind field = Form.Field(index);
        return bank switch
        {
            IsaBankSource.None => value & set.AddressMask,
            IsaBankSource.Zero => value & ProgramCounterMask(set),
            IsaBankSource.Program => InProgramBank(set, value),
            IsaBankSource.Encoded when field is not (OperandFieldKind.Relative8 or OperandFieldKind.Relative16)
                && OperandForm.FieldSize(field) * InstructionEncoding.BitsPerByte >= set.AddressBits => value & set.AddressMask,
            _ => null
        };
    }

    // An ext field's bits of the opcode word.
    private uint OpcodeBits(InstructionSet set, int index) =>
        (uint)set.OpcodeFieldValue(_encoding, index, OpcodeWord(set));

    private uint OpcodeWord(InstructionSet set)
    {
        // The bytes that the instruction doesn't have are zero.
        set.TryReadOpcodeWord([(byte)_low, (byte)(_low >> 8), (byte)(_low >> 16), (byte)(_low >> 24)], out uint word);
        return word;
    }

    // The whole instruction's bytes.
    private ReadOnlySpan<byte> CopyBytes(Span<byte> buffer)
    {
        int size = Size;
        for (int index = 0; index < size; index++) { buffer[index] = GetByte(index); }
        return buffer[..size];
    }

    /// <summary>
    ///  Copies the postbyte field's bytes, postbyte first, from a form that has one.
    /// </summary>
    /// <param name="buffer">At least <see cref="MaximumPostbyteField"/> bytes.</param>
    /// <returns>The field's bytes.</returns>
    internal ReadOnlySpan<byte> PostbyteBytes(Span<byte> buffer)
    {
        int offset = PostbyteOffset(Form);
        int count = Size - offset;
        for (int index = 0; index < count; index++) { buffer[index] = GetByte(offset + index); }
        return buffer[..count];
    }

    private int PostbyteOffset(OperandForm form) =>
        Encoding.OpcodeBytesBeforeOperands + form.FieldOffset(form.AddressField);

    /// <summary>
    ///  Gets the codec of a set that decoded a postbyte field; a set without one decodes no such field.
    /// </summary>
    internal PostbyteCodec Postbytes => InstructionSet.Postbytes
        ?? throw new InvalidOperationException($"Instruction set '{InstructionSet.Name}' has no postbyte codec.");

    // Postbyte fields are the MC6809's, whose values are 16 bits.
    private ushort PostbyteField(OperandFieldKind kind)
    {
        Span<byte> buffer = stackalloc byte[MaximumPostbyteField];
        return (ushort)Postbytes.Decode(kind, PostbyteBytes(buffer), (Address + (uint)Size) & InstructionSet.AddressMask);
    }

    // A field held in the opcode is in bits 3-5 or 5-7 of its last byte, which a split opcode puts after the operands.
    private byte LastOpcodeByte(IsaEncoding encoding, OperandForm form) =>
        GetByte(encoding.OpcodeBytePosition(encoding.OpcodeLength - 1, form.Size));

    private uint? GetRelativeTarget()
    {
        int field = RelativeTargetField(Form, firstField: 0);
        return field >= 0 ? Field(field) : null;
    }

    private int RelativeTargetField(OperandForm form, int firstField)
    {
        if (form.RelativeField >= firstField) { return form.RelativeField; }
        if (form.RelativeField >= 0)
        {
            for (int field = firstField; field < form.FieldCount; field++)
            {
                if (form.Field(field) is OperandFieldKind.Relative8 or OperandFieldKind.Relative16) { return field; }
            }
        }

        if (InstructionSet.HasOpcodePatterns)
        {
            return ExtendedField(form, ExtensionReference.Target, firstField);
        }

        return firstField == 0 && PostbyteReference == PostbyteReference.Target ? form.AddressField : -1;
    }

    /// <summary>
    ///  Gets the direct control target and which field, if any, supplied it.
    /// </summary>
    /// <param name="targetField">Receives the field index, or -1 for an implied or unknown target.</param>
    /// <returns>The normalized target, or null.</returns>
    internal uint? GetDirectTarget(out int targetField)
    {
        targetField = -1;
        if (Flow is not (DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.ConditionalBranch))
        {
            return null;
        }

        OperandForm form = Form;
        if (form.FieldCount == 0)
        {
            return form.CanImplyFixedTarget ? Encoding.FixedTarget & InstructionSet.AddressMask : null;
        }

        int firstField = form.Role == OperandRole.Pointer ? 1 : 0;
        int relative = RelativeTargetField(form, firstField);
        if (relative < 0)
        {
            return AbsoluteTarget(form, firstField, out targetField) & InstructionSet.AddressMask;
        }

        uint address = Field(relative);
        uint? target = form.AddressBank switch
        {
            IsaBankSource.None or IsaBankSource.Program => address,
            IsaBankSource.Zero => address & ProgramCounterMask(InstructionSet),
            _ => null
        };

        if (target is not null) { targetField = relative; }
        return target & InstructionSet.AddressMask;
    }

    // An absolute jump, call or branch to an encoded address, or a restart's fixed one.
    private uint? AbsoluteTarget(OperandForm form, int firstField, out int targetField)
    {
        targetField = -1;
        if (InstructionSet.HasOpcodePatterns)
        {
            // A jump or call to an absolute address, such as the 68000's JMP [$FC0000].
            int absolute = ExtendedField(form, ExtensionReference.Address, firstField);
            if (absolute >= 0)
            {
                targetField = absolute;
                return Field(absolute);
            }
        }

        if (form.FieldCount != 1) { return null; }
        OperandFieldKind field = form.Field(0);
        if (field is OperandFieldKind.Restart or OperandFieldKind.RestartNumber)
        {
            targetField = 0;
            return Operand;
        }

        if (!form.HasAddressOperand || form.IsIndexed || form.IsRegisterRelative || form.Role == OperandRole.Pointer)
        {
            return null;
        }

        uint? target = form.AddressBank switch
        {
            IsaBankSource.Program => InProgramBank(InstructionSet, Operand),
            IsaBankSource.Zero => Operand & ProgramCounterMask(InstructionSet),
            IsaBankSource.Encoded when OperandForm.FieldSize(field) * InstructionEncoding.BitsPerByte >= InstructionSet.AddressBits =>
                Operand,
            IsaBankSource.None when field == OperandFieldKind.SpecialPage
                || (field == OperandFieldKind.Word && form.Role == OperandRole.Memory) => Operand,
            _ => null
        };

        if (target is not null) { targetField = 0; }
        return target;
    }

    /// <summary>
    ///  Formats an instruction into caller storage without allocations.
    /// </summary>
    /// <param name="destination">The text destination.</param>
    /// <param name="charsWritten">The complete text length, or zero if the destination is too small.</param>
    /// <returns>Whether the complete instruction fit.</returns>
    public bool TryFormat(Span<char> destination, out int charsWritten) =>
        Disassembler.TryFormat(in this, destination, out charsWritten);

    /// <inheritdoc/>
    public override string ToString()
    {
        Span<char> text = stackalloc char[Disassembler.InstructionTextBufferSize];
        return TryFormat(text, out int length) ? text[..length].ToString()
            : throw new InvalidOperationException("The instruction formatting buffer was too small.");
    }

    // A word in the CPU's byte order.
    private ushort Word(InstructionSet set, int offset) => set.Endianness == Endianness.Little
        ? (ushort)(GetByte(offset) | (GetByte(offset + 1) << InstructionEncoding.BitsPerByte))
        : (ushort)((GetByte(offset) << InstructionEncoding.BitsPerByte) | GetByte(offset + 1));

    private uint Long(InstructionSet set, int offset) => set.Endianness == Endianness.Little
        ? (uint)(GetByte(offset) | (GetByte(offset + 1) << InstructionEncoding.BitsPerByte) | (GetByte(offset + 2) << 16))
        : (uint)((GetByte(offset) << 16) | (GetByte(offset + 1) << InstructionEncoding.BitsPerByte) | GetByte(offset + 2));
}
