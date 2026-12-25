// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Isa;

public sealed partial class InstructionSet
{
    // For a set whose opcodes are bit patterns: each encoding's pattern and its ext fields' classes by field, while
    // building and then for decoding, and the encoding of every opcode word, -1 for none.
    private List<(OpcodePattern Pattern, byte[]? Classes)>? _patterns;
    private int[]? _wordDecode;

    // Whether some of the patterns are one byte and others two, the opcode and the byte after it.
    private bool _mixedPatterns;

    /// <summary>
    ///  Gets the codec for the set's ext fields, or <see langword="null"/> when the set has none or its
    ///  description was parsed without one.
    /// </summary>
    public ExtensionWordCodec? Extensions { get; private init; }

    /// <summary>
    ///  Gets whether the set's opcodes are given as bit patterns of 8 or 16 bits, with operand fields in their bits.
    /// </summary>
    public bool HasOpcodePatterns => _patterns is not null;

    /// <summary>
    ///  Gets the length in bytes of the opcode word of a set whose opcodes are bit patterns: 1 or 2, or 0 for a set
    ///  without bit patterns.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A set may give some opcodes as one byte and others as two, as the 8086's have a second byte where it selects
    ///   the instruction or its operands. Its opcode words are 2 bytes, the first the high one whatever the set's byte
    ///   order, and a one-byte opcode leaves the low one unused: <see cref="IsaEncoding.OpcodeLength"/> says how many
    ///   bytes an encoding has.
    ///  </para>
    /// </remarks>
    public int OpcodeWordSize { get; private set; }

    /// <summary>
    ///  Reads an opcode word of <see cref="OpcodeWordSize"/> bytes in the order the set has them.
    /// </summary>
    /// <param name="bytes">The bytes, opcode word first.</param>
    /// <param name="word">Receives the word.</param>
    /// <returns>
    ///  Whether the set has bit patterns and there are bytes enough; one is enough, the other read as zero, in a set
    ///  that has one-byte opcodes.
    /// </returns>
    public bool TryReadOpcodeWord(ReadOnlySpan<byte> bytes, out uint word)
    {
        word = 0;
        int size = OpcodeWordSize;
        if (size == 0 || bytes.Length < (_mixedPatterns ? 1 : size))
        {
            return false;
        }

        if (_mixedPatterns)
        {
            word = (uint)(bytes[0] << 8 | (bytes.Length > 1 ? bytes[1] : 0));
        }
        else if (size == 1)
        {
            word = bytes[0];
        }
        else if (Endianness == Endianness.Big)
        {
            word = (uint)(bytes[0] << 8 | bytes[1]);
        }
        else
        {
            word = (uint)(bytes[0] | bytes[1] << 8);
        }

        return true;
    }

    /// <summary>
    ///  Writes an encoding's opcode word as its one or two bytes, in the order the set has them.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="destination">Where the word goes.</param>
    /// <param name="word">The word.</param>
    /// <exception cref="InvalidOperationException">The set's opcodes are not bit patterns.</exception>
    public void WriteOpcodeWord(int encoding, Span<byte> destination, uint word)
    {
        switch (OpcodeWordSize == 0 ? 0 : _encodingArray[encoding].OpcodeLength)
        {
            case 1 when _mixedPatterns:
                destination[0] = (byte)(word >> 8);
                break;
            case 1:
                destination[0] = (byte)word;
                break;
            case 2:
                bool big = _mixedPatterns || Endianness == Endianness.Big;
                destination[big ? 0 : 1] = (byte)(word >> 8);
                destination[big ? 1 : 0] = (byte)word;
                break;
            default:
                throw new InvalidOperationException("The set's opcodes are not bit patterns.");
        }
    }

    /// <summary>
    ///  Gets an operand field held in an opcode word's bits: an unsigned number, a signed one, a quick count with
    ///  all bits clear for one more than the largest, or the bits of an ext field for its codec.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="field">The field index, of a field held in the opcode's bits.</param>
    /// <param name="word">The opcode word.</param>
    /// <returns>The field's value.</returns>
    /// <exception cref="ArgumentException">The encoding holds no such field in its opcode bits.</exception>
    public int OpcodeFieldValue(int encoding, int field, uint word)
    {
        OpcodeFieldBinding binding = BindingOf(encoding, field);
        uint bits = binding.Extract(word);
        int width = binding.Width;
        return _formArray[_encodingArray[encoding].Form].Field(field) switch
        {
            OperandFieldKind.SignedOpcodeBits => (int)(bits << (32 - width)) >> (32 - width),
            OperandFieldKind.QuickOpcodeBits => bits == 0 ? 1 << width : (int)bits,
            _ => (int)bits
        };
    }

    /// <summary>
    ///  Puts an operand field's value into an opcode word's bits, the inverse of <see cref="OpcodeFieldValue"/>.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="field">The field index, of a field held in the opcode's bits.</param>
    /// <param name="word">The opcode word.</param>
    /// <param name="value">The field's value.</param>
    /// <param name="result">Receives the word with the field's bits replaced.</param>
    /// <returns>Whether the value fits the field.</returns>
    /// <exception cref="ArgumentException">The encoding holds no such field in its opcode bits.</exception>
    public bool TryPutOpcodeField(int encoding, int field, uint word, int value, out uint result)
    {
        OpcodeFieldBinding binding = BindingOf(encoding, field);
        int width = binding.Width;
        long limit = 1L << width;
        bool fits = _formArray[_encodingArray[encoding].Form].Field(field) switch
        {
            OperandFieldKind.SignedOpcodeBits => value >= -(limit >> 1) && value < (limit >> 1),
            OperandFieldKind.QuickOpcodeBits => value >= 1 && value <= limit,
            _ => value >= 0 && value < limit
        };

        result = fits ? binding.Insert(word, (uint)value) : word;
        return fits;
    }

    /// <summary>
    ///  Gets whether an operand field is held in bits of its encoding's opcode word, as a register number or an
    ///  address's mode and register are; an ext field such as an immediate has only extension words.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="field">The field index.</param>
    /// <returns>Whether the field has opcode bits.</returns>
    public bool HasOpcodeField(int encoding, int field) =>
        _patterns is { } patterns
            && (uint)encoding < (uint)patterns.Count
            && patterns[encoding].Pattern.Binding(field) is { Widths.Length: > 0 };

    /// <summary>
    ///  Gets the encoding an opcode word decodes as, so an assembler can check that the word it built reads back as
    ///  the instruction it meant.
    /// </summary>
    /// <param name="word">The opcode word.</param>
    /// <param name="encoding">Receives the encoding ID, or -1.</param>
    /// <returns>Whether the word decodes as an encoding of this set; never for a set without bit patterns.</returns>
    public bool TryDecodeOpcodeWord(uint word, out int encoding)
    {
        encoding = _wordDecode is { } words && word < (uint)words.Length ? words[word] : -1;
        return encoding >= 0;
    }

    /// <summary>
    ///  Gets the class of an ext field, as the set's <see cref="Extensions"/> codec numbers it.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="field">The field index, of an ext field.</param>
    /// <returns>The class.</returns>
    /// <exception cref="ArgumentException">
    ///  The field is no ext field, or the set has no codec to number its class.
    /// </exception>
    public byte ExtendedFieldClass(int encoding, int field)
    {
        OpcodeFieldBinding binding = BindingOf(encoding, field);
        return binding.ClassName is not null && _patterns is { } patterns && patterns[encoding].Classes is { } classes
            ? classes[field]
            : throw new ArgumentException("The field is no ext field the set's codec knows.", nameof(field));
    }

    /// <summary>
    ///  Finds an operand field's bytes in a decoded instruction whose opcode is given as a bit pattern: an ext
    ///  field's extension words, or a fixed-size field's operand bytes.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="field">The field index.</param>
    /// <param name="bytes">The whole instruction, opcode word first.</param>
    /// <param name="offset">
    ///  Receives the offset of the field's first byte, or of where it would be when the field takes none, as a
    ///  field held only in opcode bits does.
    /// </param>
    /// <param name="size">Receives the field's length in bytes.</param>
    /// <returns>Whether the instruction is long enough for its fields and the codec accepts their words.</returns>
    /// <exception cref="ArgumentException">The encoding's opcode is not a bit pattern.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The form has no such field.</exception>
    public bool TryGetFieldBytes(int encoding, int field, ReadOnlySpan<byte> bytes, out int offset, out int size)
    {
        if (_patterns is not { } patterns || (uint)encoding >= (uint)patterns.Count)
        {
            throw new ArgumentException("The encoding's opcode is not a bit pattern.", nameof(encoding));
        }

        if ((uint)field >= (uint)_formArray[_encodingArray[encoding].Form].FieldCount)
        {
            throw new ArgumentOutOfRangeException(nameof(field), field, "The encoding's form has no such field.");
        }

        offset = 0;
        size = 0;
        return TryReadOpcodeWord(bytes, out uint word)
            && TryWalkFields(patterns[encoding], encoding, word, bytes, field, out offset, out size, out _);
    }

    // Walks a pattern's fields from the opcode word: fixed-size fields' bytes, and between them ext fields' words, in
    // the order of the form's fields or its extension order. Gives the position and length of one field, if asked,
    // and the length of every ext field's words together.
    private bool TryWalkFields(
        (OpcodePattern Pattern, byte[]? Classes) entry,
        int encoding,
        uint word,
        ReadOnlySpan<byte> bytes,
        int target,
        out int offset,
        out int size,
        out int extra)
    {
        offset = 0;
        size = 0;
        extra = 0;
        (OpcodePattern pattern, byte[]? classes) = entry;
        OperandForm form = _formArray[_encodingArray[encoding].Form];
        ExtensionWordCodec? codec = classes is null ? null : Extensions;
        int position = pattern.Size;
        for (int index = 0; index < form.FieldCount; index++)
        {
            int field = form.EncodedFieldIndex(index);
            OperandFieldKind kind = form.Field(field);
            int fieldSize = OperandForm.FieldSize(kind);
            if (kind == OperandFieldKind.Extended && codec is not null && classes is not null)
            {
                uint bits = pattern.Binding(field) is { } binding ? binding.Extract(word) : 0;
                ReadOnlySpan<byte> extension = position <= bytes.Length ? bytes[position..] : [];
                if (!codec.TryGetSize(classes[field], bits, extension, out fieldSize)) { return false; }
                extra += fieldSize;
            }

            if (field == target)
            {
                offset = position;
                size = fieldSize;
            }

            position += fieldSize;
        }

        return position <= bytes.Length || target < 0;
    }

    private OpcodeFieldBinding BindingOf(int encoding, int field) =>
        _patterns is { } patterns && (uint)encoding < (uint)patterns.Count && patterns[encoding].Pattern.Binding(field) is { } binding
            ? binding
            : throw new ArgumentException("The encoding holds no such field in its opcode bits.", nameof(field));

    // Numbers the pattern's ext classes with the set's codec; without one, its ext fields have none.
    private void AddPattern(OpcodePattern pattern, OperandForm form)
    {
        byte[]? classes = null;
        foreach (OpcodeFieldBinding binding in pattern.Bindings)
        {
            if (binding.ClassName is not { } className || Extensions is not { } codec) { continue; }
            classes ??= new byte[form.FieldCount];
            if (!codec.TryGetClass(className, out classes[binding.Field]))
            {
                throw new FormatException($"Instruction set '{Name}': the codec knows no class '{className}'.");
            }
        }

        if (_mixedPatterns && pattern.Size == 1) { pattern = pattern.WithUnusedByte(); }
        OpcodeWordSize = _mixedPatterns ? 2 : pattern.Size;
        (_patterns ??= []).Add((pattern, classes));
    }

    // Every opcode word decodes as the pattern that matches it and fixes the most bits. The patterns are placed
    // most specific first, so one that fixes fewer bits only fills the words left; two that fix as many and both
    // match a word that no more specific pattern takes are an error.
    private void BuildWordDecode(List<(OpcodePattern Pattern, byte[]? Classes)> patterns)
    {
        int wordCount = 1 << (OpcodeWordSize * 8);
        int[] words = new int[wordCount];
        for (int index = 0; index < words.Length; index++) { words[index] = -1; }
        int[] order = new int[patterns.Count];
        int[] fixedBits = new int[patterns.Count];
        for (int index = 0; index < order.Length; index++)
        {
            order[index] = index;
            fixedBits[index] = patterns[index].Pattern.FixedBits;
        }

        // Most fixed bits first; an encoding ID breaks ties, so the order is the same on every run.
        Array.Sort(order, (left, right) => fixedBits[left] != fixedBits[right]
            ? fixedBits[right].CompareTo(fixedBits[left])
            : left.CompareTo(right));

        foreach (int encoding in order)
        {
            (OpcodePattern pattern, byte[]? classes) = patterns[encoding];
            OperandForm form = Forms[_encodings[encoding].Form];
            if (HasExtendedField(form) && classes is null) { continue; }
            uint free = ~(uint)pattern.Mask & (uint)(wordCount - 1);
            for (uint bits = free; ; bits = (bits - 1) & free)
            {
                uint word = pattern.Value | bits;
                if (IsValid(pattern, classes, form, word))
                {
                    int other = words[word];
                    if (other < 0)
                    {
                        words[word] = encoding;
                    }
                    else if (fixedBits[other] == fixedBits[encoding])
                    {
                        string first = $"{_mnemonics[_encodings[other].Mnemonic]} {Forms[_encodings[other].Form].Name}";
                        string second = $"{_mnemonics[_encodings[encoding].Mnemonic]} {form.Name}";
                        string hex = word.ToString(OpcodeWordSize == 1 ? "X2" : "X4", CultureInfo.InvariantCulture);
                        throw new FormatException($"Instruction set '{Name}': {first} and {second} both decode ${hex}.");
                    }
                }

                if (bits == 0) { break; }
            }
        }

        _wordDecode = words;
    }

    private static bool HasExtendedField(OperandForm form)
    {
        for (int index = 0; index < form.FieldCount; index++)
        {
            if (form.Field(index) == OperandFieldKind.Extended) { return true; }
        }

        return false;
    }

    // Whether every ext field's bits are valid in its class, as the codec says.
    private bool IsValid(OpcodePattern pattern, byte[]? classes, OperandForm form, uint word)
    {
        if (classes is null || Extensions is not { } codec) { return true; }
        foreach (OpcodeFieldBinding binding in pattern.Bindings)
        {
            if (form.Field(binding.Field) == OperandFieldKind.Extended
                && !codec.IsValid(classes[binding.Field], binding.Extract(word)))
            {
                return false;
            }
        }

        return true;
    }

    // An opcode word, then the operand bytes and extension words of its fields in order.
    private bool TryDecodeWord(
        int[] words,
        List<(OpcodePattern Pattern, byte[]? Classes)> patterns,
        ReadOnlySpan<byte> bytes,
        out int encoding,
        out int size)
    {
        size = 0;
        encoding = -1;
        if (!TryReadOpcodeWord(bytes, out uint word)) { return false; }
        encoding = words[word];
        if (encoding < 0) { return false; }

        // A missing second byte reads as zero, which says nothing of an opcode that has one.
        if (bytes.Length < patterns[encoding].Pattern.Size)
        {
            encoding = -1;
            return false;
        }

        if (!TryWalkFields(patterns[encoding], encoding, word, bytes, -1, out _, out _, out int extra))
        {
            return false;
        }

        size = _sizeArray[encoding] + extra;
        return true;
    }
}
