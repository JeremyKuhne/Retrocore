// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Isa;

public sealed partial class InstructionSet
{
    // For a set whose opcodes are bit patterns: each encoding's pattern and its ext fields' classes by field, while
    // building and then for decoding, and the encoding of every opcode word, -1 for none. Where opcodes have up to three
    // bytes, the table is of the first two, and has below -1 for a pair that three-byte opcodes begin with: -2 for the
    // first of the 256-word tables that follow it, one for each value of the third byte, -3 for the second, and so on.
    // Where they have up to two words, it is of the first, and a word that a second one follows has the number of a
    // list of the encodings to try: -2 for the first of _longWords, and so on.
    private List<(OpcodePattern Pattern, byte[]? Classes)>? _patterns;
    private int[]? _wordDecode;
    private int[][]? _longWords;

    // The two-byte words, and the third bytes of a pair.
    private const int PairCount = 1 << 16;
    private const int ThirdByteCount = 1 << 8;

    // Whether opcode words have their first byte highest, whatever the set's byte order: some patterns are shorter than
    // others, or have three bytes.
    private bool _opcodesInByteOrder;

    /// <summary>
    ///  Gets the codec for the set's ext fields, or <see langword="null"/> when the set has none or its
    ///  description was parsed without one.
    /// </summary>
    public ExtensionWordCodec? Extensions { get; private init; }

    /// <summary>
    ///  Gets whether the set's opcodes are given as bit patterns of 8, 16, 24 or 32 bits, with operand fields in
    ///  their bits.
    /// </summary>
    public bool HasOpcodePatterns => _patterns is not null;

    /// <summary>
    ///  Gets the length in bytes of the opcode word of a set whose opcodes are bit patterns: 1 to 4, or 0 for a set
    ///  without bit patterns.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A set may give some opcodes as one byte and others as two, as the 8086's have a second byte where it selects
    ///   the instruction or its operands, as three, as the 80286's after <c>0F</c>, or as four, as the 68030's with a
    ///   second word. Its opcode words are as long as its longest opcode, the first byte the high one whatever the
    ///   set's byte order, and a shorter opcode leaves the low ones unused: <see cref="IsaEncoding.OpcodeLength"/> says
    ///   how many bytes an encoding has.
    ///  </para>
    /// </remarks>
    public int OpcodeWordSize { get; private set; }

    /// <summary>
    ///  Reads an opcode word of <see cref="OpcodeWordSize"/> bytes in the order the set has them.
    /// </summary>
    /// <param name="bytes">The bytes, opcode word first.</param>
    /// <param name="word">Receives the word.</param>
    /// <returns>
    ///  Whether the set has bit patterns and there are bytes enough; one is enough, the others read as zero, in a set
    ///  whose opcodes differ in length or have more than two bytes.
    /// </returns>
    public bool TryReadOpcodeWord(ReadOnlySpan<byte> bytes, out uint word)
    {
        word = 0;
        int size = OpcodeWordSize;
        if (size == 0 || bytes.Length < (_opcodesInByteOrder ? 1 : size))
        {
            return false;
        }

        if (_opcodesInByteOrder)
        {
            for (int index = 0; index < size; index++)
            {
                word = word << 8 | (index < bytes.Length ? bytes[index] : 0u);
            }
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
    ///  Writes an encoding's opcode word as its one to four bytes, in the order the set has them.
    /// </summary>
    /// <param name="encoding">The encoding ID, of an opcode given as a bit pattern.</param>
    /// <param name="destination">Where the word goes.</param>
    /// <param name="word">The word.</param>
    /// <exception cref="InvalidOperationException">The set's opcodes are not bit patterns.</exception>
    public void WriteOpcodeWord(int encoding, Span<byte> destination, uint word)
    {
        if (OpcodeWordSize == 0) { throw new InvalidOperationException("The set's opcodes are not bit patterns."); }
        int length = _encodingArray[encoding].OpcodeLength;
        bool highFirst = _opcodesInByteOrder || Endianness == Endianness.Big;
        for (int index = 0; index < length; index++)
        {
            destination[index] = (byte)(word >> ((highFirst ? OpcodeWordSize - 1 - index : index) * 8));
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
        encoding = _wordDecode is { } words && word < 1UL << (OpcodeWordSize * 8) ? EncodingOf(words, word) : -1;
        return encoding >= 0;
    }

    // The encoding of an opcode word that is no longer than the set's.
    private int EncodingOf(int[] words, uint word)
    {
        if (OpcodeWordSize < 3) { return words[word]; }
        if (OpcodeWordSize == 4) { return LongEncodingOf(words, word); }
        int entry = words[word >> 8];
        return entry >= -1 ? entry : words[ThirdByteTable(entry) + (int)(word & 0xFF)];
    }

    // The encoding of an opcode word of two, or of one whose second isn't the opcode's.
    private int LongEncodingOf(int[] words, uint word)
    {
        int entry = words[word >> 16];
        if (entry >= -1 || _longWords is not { } lists || _patterns is not { } patterns) { return entry; }
        foreach (int encoding in lists[-2 - entry])
        {
            (OpcodePattern pattern, byte[]? classes) = patterns[encoding];
            if ((word & pattern.Mask) == pattern.Value
                && IsValid(pattern, classes, _formArray[_encodingArray[encoding].Form], word))
            {
                return encoding;
            }
        }

        return -1;
    }

    // Where the table is that a pair's entry below -1 stands for.
    private static int ThirdByteTable(int entry) => PairCount + (-2 - entry) * ThirdByteCount;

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

        (_patterns ??= []).Add((pattern.InWord(OpcodeWordSize), classes));
    }

    // Every opcode word decodes as the pattern that matches it and fixes the most bits. The patterns are placed
    // most specific first, so one that fixes fewer bits only fills the words left; two that fix as many and both
    // match a word that no more specific pattern takes are an error.
    private void BuildWordDecode(List<(OpcodePattern Pattern, byte[]? Classes)> patterns)
    {
        if (OpcodeWordSize == 4)
        {
            BuildLongWordDecode(patterns);
            return;
        }

        // Three-byte words are too many for a table of all. Only a few pairs of bytes have a third byte in the opcode.
        bool hasThirdBytes = OpcodeWordSize == 3;
        int tableCount = hasThirdBytes ? PairCount : 1 << (OpcodeWordSize * 8);
        Dictionary<uint, int> pairs = [];
        if (hasThirdBytes)
        {
            foreach ((OpcodePattern pattern, _) in patterns)
            {
                uint pair = pattern.Value >> 8;
                if (pattern.Size == 3 && !pairs.ContainsKey(pair)) { pairs.Add(pair, -2 - pairs.Count); }
            }
        }

        int[] words = new int[tableCount + pairs.Count * ThirdByteCount];
        for (int index = 0; index < words.Length; index++) { words[index] = -1; }

        int[] order = MostSpecificFirst(patterns, out int[] fixedBits);
        foreach (int encoding in order)
        {
            (OpcodePattern pattern, byte[]? classes) = patterns[encoding];
            OperandForm form = Forms[_encodings[encoding].Form];
            if (HasExtendedField(form) && classes is null) { continue; }

            // The table has a shorter pattern once for each pair, whatever the byte after it.
            int unused = hasThirdBytes && pattern.Size < 3 ? 8 : 0;
            uint free = (~pattern.Mask & ((1u << (OpcodeWordSize * 8)) - 1)) >> unused;
            for (uint bits = free; ; bits = (bits - 1) & free)
            {
                uint word = pattern.Value | bits << unused;
                if (IsValid(pattern, classes, form, word))
                {
                    int place = !hasThirdBytes
                        ? (int)word
                        : unused != 0 ? (int)(word >> 8) : ThirdByteTable(pairs[word >> 8]) + (int)(word & 0xFF);

                    int other = words[place];
                    if (other < 0)
                    {
                        words[place] = encoding;
                    }
                    else if (fixedBits[other] == fixedBits[encoding])
                    {
                        throw Ambiguous(other, encoding, word);
                    }
                }

                if (bits == 0) { break; }
            }
        }

        // A pair's own encoding, where it has one, takes the third bytes that no longer opcode does.
        foreach (KeyValuePair<uint, int> pair in pairs)
        {
            int shorter = words[pair.Key];
            int table = ThirdByteTable(pair.Value);
            for (int index = 0; index < ThirdByteCount && shorter >= 0; index++)
            {
                int longer = words[table + index];
                if (longer < 0)
                {
                    words[table + index] = shorter;
                }
                else if (fixedBits[longer] == fixedBits[shorter])
                {
                    throw Ambiguous(shorter, longer, pair.Key << 8 | (uint)index);
                }
            }

            words[pair.Key] = pair.Value;
        }

        _wordDecode = words;
    }

    // The encodings, most fixed bits first; an encoding ID breaks ties, so the order is the same on every run.
    private static int[] MostSpecificFirst(
        List<(OpcodePattern Pattern, byte[]? Classes)> patterns,
        out int[] fixedBits)
    {
        int[] order = new int[patterns.Count];
        int[] counts = new int[patterns.Count];
        for (int index = 0; index < order.Length; index++)
        {
            order[index] = index;
            counts[index] = patterns[index].Pattern.FixedBits;
        }

        Array.Sort(order, (left, right) => counts[left] != counts[right]
            ? counts[right].CompareTo(counts[left])
            : left.CompareTo(right));

        fixedBits = counts;
        return order;
    }

    // A table of the first words: the encodings of patterns of one word as BuildWordDecode places them, and for a word
    // that patterns of two words begin with, a list of these and then the one-word pattern's, most fixed bits first.
    private void BuildLongWordDecode(List<(OpcodePattern Pattern, byte[]? Classes)> patterns)
    {
        const int FirstWordShift = 16;
        int[] words = new int[1 << FirstWordShift];
        for (int index = 0; index < words.Length; index++) { words[index] = -1; }

        int[] order = MostSpecificFirst(patterns, out int[] fixedBits);
        Dictionary<uint, List<int>> longer = [];
        foreach (int encoding in order)
        {
            (OpcodePattern pattern, byte[]? classes) = patterns[encoding];
            OperandForm form = Forms[_encodings[encoding].Form];
            if (pattern.Size is not (2 or 4))
            {
                throw new FormatException($"Instruction set '{Name}' has opcodes of four bytes, so the others need two.");
            }

            if (HasExtendedField(form) && classes is null) { continue; }
            uint first = pattern.Value >> FirstWordShift;
            uint free = ~pattern.Mask >> FirstWordShift;
            for (uint bits = free; ; bits = (bits - 1) & free)
            {
                uint word = first | bits;
                if (pattern.Size == 4)
                {
                    if (!longer.TryGetValue(word, out List<int>? list))
                    {
                        list = [];
                        longer.Add(word, list);
                    }


                    foreach (int other in list)
                    {
                        // Classes may tell two patterns apart, as they do divisions with one register or two.
                        OpcodePattern listed = patterns[other].Pattern;
                        if (fixedBits[other] == fixedBits[encoding]
                            && patterns[other].Classes is null
                            && classes is null
                            && ((listed.Value ^ pattern.Value) & listed.Mask & pattern.Mask) == 0)
                        {
                            throw Ambiguous(other, encoding, (word << FirstWordShift) | listed.Value | pattern.Value);
                        }
                    }

                    list.Add(encoding);
                }
                else if (IsValid(pattern, classes, form, word << FirstWordShift))
                {
                    int other = words[word];
                    if (other < 0)
                    {
                        words[word] = encoding;
                    }
                    else if (fixedBits[other] == fixedBits[encoding])
                    {
                        throw Ambiguous(other, encoding, word << FirstWordShift);
                    }
                }

                if (bits == 0) { break; }
            }
        }

        int[][] lists = new int[longer.Count][];
        int count = 0;
        foreach (KeyValuePair<uint, List<int>> pair in longer)
        {
            if (words[pair.Key] >= 0) { pair.Value.Add(words[pair.Key]); }
            words[pair.Key] = -2 - count;
            lists[count++] = [.. pair.Value];
        }

        _longWords = lists;
        _wordDecode = words;
    }

    private FormatException Ambiguous(int first, int second, uint word)
    {
        string hex = word.ToString($"X{OpcodeWordSize * 2}", CultureInfo.InvariantCulture);
        return new($"Instruction set '{Name}': {Describe(first)} and {Describe(second)} both decode ${hex}.");

        string Describe(int encoding) =>
            $"{_mnemonics[_encodings[encoding].Mnemonic]} {Forms[_encodings[encoding].Form].Name}";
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
        encoding = EncodingOf(words, word);
        if (encoding < 0) { return false; }

        // A missing byte reads as zero, which says nothing of an opcode that has one.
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
