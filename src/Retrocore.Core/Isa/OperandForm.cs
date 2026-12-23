// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  An operand form: the native syntax an operand takes, and the fields its encoding carries.
/// </summary>
/// <remarks>
///  <para>
///   A pattern is literal text with <c>{}</c> where an expression goes, such as <c>#{}</c>, <c>({}),Y</c> or
///   <c>[IX{}],{}</c>; the empty pattern matches no operand. Each hole holds the next field, except that a
///   pattern with one hole and a form with several fields takes them as a comma-separated list. Forms that
///   share a pattern are alternatives, chosen by what the mnemonic has, or, for a narrow form
///   (<see cref="NarrowOf"/>), by whether the value fits.
///  </para>
/// </remarks>
public sealed class OperandForm
{
    private readonly OperandFieldKind[] _fields;
    private readonly int[] _offsets;
    private readonly int _size;

    /// <summary>
    ///  Creates a form.
    /// </summary>
    /// <param name="id">The dense ID, its position in the description.</param>
    /// <param name="name">The name, such as <c>ZeroPage</c>.</param>
    /// <param name="patterns">The operand patterns that select it.</param>
    /// <param name="fields">The encoded fields, in order.</param>
    public OperandForm(ushort id, string name, IReadOnlyList<string> patterns, IReadOnlyList<OperandFieldKind> fields)
    {
        Id = id;
        Name = name;
        Patterns = patterns;
        Fields = fields;
        _fields = [.. fields];
        _offsets = new int[_fields.Length];
        int size = 0;
        for (int index = 0; index < _fields.Length; index++)
        {
            _offsets[index] = size;
            IsaStateWidth width = _fields[index] switch
            {
                OperandFieldKind.ImmediateM => IsaStateWidth.Accumulator,
                OperandFieldKind.ImmediateX => IsaStateWidth.Index,
                _ => IsaStateWidth.Fixed
            };

            if (width != IsaStateWidth.Fixed)
            {
                if (_fields.Length != 1)
                {
                    throw new ArgumentException("A state-dependent field must be the only operand field.", nameof(fields));
                }

                StateWidth = width;
            }
            else
            {
                size += FieldSize(_fields[index]);
            }

            if (RelativeField < 0 && _fields[index] is OperandFieldKind.Relative8 or OperandFieldKind.Relative16)
            {
                RelativeField = index;
            }

            if (OpcodeField < 0 && IsOpcodeField(_fields[index])) { OpcodeField = index; }
        }

        _size = size;
        AddressField = MainField(patterns, _fields);

        // Where the canonical (first) pattern's holes are, so formatting never searches for them.
        List<int> holes = [];
        string canonical = patterns.Count == 0 ? "" : patterns[0];
        int hole = canonical.IndexOf("{}", StringComparison.Ordinal);
        while (hole >= 0)
        {
            holes.Add(hole);
            hole = canonical.IndexOf("{}", hole + 2, StringComparison.Ordinal);
        }

        _holes = [.. holes];
    }

    private readonly int[] _holes;

    /// <summary>
    ///  Gets where each hole of the first pattern, the canonical syntax, starts.
    /// </summary>
    public ReadOnlySpan<int> CanonicalHoles => _holes;

    /// <summary>
    ///  Gets the dense ID.
    /// </summary>
    public ushort Id { get; }

    /// <summary>
    ///  Gets the name.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the operand patterns that select the form.
    /// </summary>
    public IReadOnlyList<string> Patterns { get; }

    /// <summary>
    ///  Gets the encoded fields, in order.
    /// </summary>
    public IReadOnlyList<OperandFieldKind> Fields { get; }

    /// <summary>
    ///  Gets the number of fields.
    /// </summary>
    public int FieldCount => _fields.Length;

    /// <summary>
    ///  Gets whether the opcode alone can identify the destination.
    /// </summary>
    internal bool CanImplyFixedTarget => FieldCount == 0
        && Role == OperandRole.None
        && !IsBankQualified
        && !IsIndexed
        && !IsRegisterRelative;

    /// <summary>
    ///  Gets the index of the field that holds the operand's address or postbyte: the first, except after a leading
    ///  immediate, as in the HD6309's <c>OIM #{},{}</c>, or a leading bit number, as in the MELPS 740's <c>SEB {},{}</c>.
    /// </summary>
    public int AddressField { get; }

    private static int MainField(IReadOnlyList<string> patterns, OperandFieldKind[] fields)
    {
        for (int index = 0; index < fields.Length; index++)
        {
            if (IsPostbyte(fields[index])) { return index; }
        }

        bool bitFirst = fields.Length >= 2
            && fields[0] == OperandFieldKind.HighBitNumber
            && fields[1] == OperandFieldKind.Byte;

        bool immediateFirst = fields.Length == 2
            && fields[0] == OperandFieldKind.Byte
            && fields[1] is OperandFieldKind.Byte or OperandFieldKind.Word
            && patterns.Count != 0
            && patterns[0].StartsWith("#{},{}", StringComparison.Ordinal);

        return bitFirst || immediateFirst ? 1 : 0;
    }

    /// <summary>
    ///  Gets whether the address field can carry an address rather than a displacement or other value.
    /// </summary>
    internal bool HasAddressOperand => _fields.Length != 0
        && _fields[AddressField] is OperandFieldKind.Byte
            or OperandFieldKind.Word
            or OperandFieldKind.Long
            or OperandFieldKind.Relative8
            or OperandFieldKind.Relative16
            or OperandFieldKind.SpecialPage;

    /// <summary>
    ///  Gets the index of the first relative field, or -1 when there is none.
    /// </summary>
    public int RelativeField { get; } = -1;

    /// <summary>
    ///  Gets a field's kind without an interface call.
    /// </summary>
    /// <param name="index">The field index.</param>
    /// <returns>The kind.</returns>
    public OperandFieldKind Field(int index) => _fields[index];

    /// <summary>
    ///  Gets where a field starts among the operand bytes after the opcode.
    /// </summary>
    /// <param name="index">The field index.</param>
    /// <returns>The byte offset.</returns>
    public int FieldOffset(int index) => _offsets[ReverseFields ? 1 - index : index];

    /// <summary>
    ///  Gets the source-order index of a field at a given position in encoded order.
    /// </summary>
    /// <param name="position">The zero-based position in encoded order.</param>
    /// <returns>The index into <see cref="Fields"/>.</returns>
    internal int EncodedFieldIndex(int position) => ExtensionOrder.Count != 0
        ? ExtensionOrder[position]
        : ReverseFields ? FieldCount - 1 - position : position;

    /// <summary>
    ///  Gets whether two byte fields appear in reverse order on the wire.
    /// </summary>
    internal bool ReverseFields { get; init; }

    /// <summary>
    ///  Gets the bank of the address ultimately referenced.
    /// </summary>
    public IsaBankSource AddressBank { get; internal init; }

    /// <summary>
    ///  Gets whether the form qualifies the bank of an operand address or of a pointer fetch.
    /// </summary>
    public bool IsBankQualified => AddressBank != IsaBankSource.None || PointerBank != IsaBankSource.None;

    /// <summary>
    ///  Gets the bank used to read an indirect pointer, if specified.
    /// </summary>
    internal IsaBankSource PointerBank { get; init; }

    /// <summary>
    ///  Gets the operand size in bytes, after the opcode.
    /// </summary>
    /// <exception cref="InvalidOperationException">The size depends on CPU mode.</exception>
    public int Size => StateWidth == IsaStateWidth.Fixed
        ? _size
        : throw new InvalidOperationException("The operand size depends on CPU mode.");

    /// <summary>
    ///  Gets the mode dependency of the operand size.
    /// </summary>
    internal IsaStateWidth StateWidth { get; }

    /// <summary>
    ///  Gets the operand size for the supplied mode, if known.
    /// </summary>
    /// <param name="state">The known CPU mode bits.</param>
    /// <returns>The size in bytes, or null if the required state is unknown.</returns>
    internal int? SizeFor(IsaDecodeState state) => StateWidth == IsaStateWidth.Fixed ? _size : state.ByteCount(StateWidth);

    /// <summary>
    ///  Gets whether a mnemonic that has this form takes it for any operand, as relative branches do.
    /// </summary>
    public bool Exclusive { get; init; }

    /// <summary>
    ///  Gets the ID of the wider form this one is a narrow alternative of, such as zero page for absolute; -1
    ///  when it is not one.
    /// </summary>
    public int NarrowOf { get; init; } = -1;

    /// <summary>
    ///  Gets the ID of this form's narrow alternative; -1 when it has none.
    /// </summary>
    public int Narrow { get; internal set; } = -1;

    /// <summary>
    ///  Gets what the operand refers to: memory or a pointer. A register-relative form uses its field as an offset.
    /// </summary>
    public OperandRole Role { get; init; }

    /// <summary>
    ///  Gets whether an index register participates in the address.
    /// </summary>
    public bool IsIndexed { get; init; }

    /// <summary>
    ///  Gets whether the encoded field is an offset from a register, rather than a static base address.
    /// </summary>
    public bool IsRegisterRelative { get; init; }

    /// <summary>
    ///  Gets the diagnostic for an operand with the wrong number of fields, for a form with several.
    /// </summary>
    public string? FieldMessage { get; init; }

    /// <summary>
    ///  Gets the field indexes in the order their extension words follow the opcode, where that differs from the
    ///  order of the operands, as in the 68000's <c>MOVEM [8,A0],D0-D3</c>, whose register list word comes first;
    ///  empty when they follow in field order.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Only a form whose fields are all opcode-bit or <see cref="OperandFieldKind.Extended"/> fields, with no
    ///   operand bytes, has an order, so only extension words move. An ext field's words are found by walking the
    ///   fields in this order with the set's <see cref="ExtensionWordCodec"/>, not by <see cref="FieldOffset"/>.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<int> ExtensionOrder { get; init; } = [];

    /// <summary>
    ///  Gets whether the form takes a narrow address, such as a zero-page one, alone or as the narrow
    ///  alternative of a wider form.
    /// </summary>
    public bool IsNarrow { get; init; }

    /// <summary>
    ///  Gets whether the form's length depends on its operand through an indexed postbyte and the offset bytes it
    ///  selects. An <see cref="OperandFieldKind.Extended"/> field's length depends on its bits too, which decoding
    ///  sizes through the set's <see cref="ExtensionWordCodec"/>.
    /// </summary>
    public bool HasVariableSize => _fields.Length != 0 && _fields[AddressField] == OperandFieldKind.IndexedPostbyte;

    /// <summary>
    ///  Gets whether the form's last field, <see cref="AddressField"/>, is a postbyte field, which the instruction
    ///  set's <see cref="PostbyteCodec"/> decodes, sizes, formats and encodes.
    /// </summary>
    public bool HasPostbyte => _fields.Length != 0 && IsPostbyte(_fields[AddressField]);

    /// <summary>
    ///  Gets whether a field kind is a postbyte field.
    /// </summary>
    /// <param name="field">The field.</param>
    /// <returns>Whether a <see cref="PostbyteCodec"/> handles it.</returns>
    public static bool IsPostbyte(OperandFieldKind field) => field is OperandFieldKind.IndexedPostbyte
        or OperandFieldKind.RegisterPair
        or OperandFieldKind.SystemStackMask
        or OperandFieldKind.UserStackMask
        or OperandFieldKind.RegisterOperands
        or OperandFieldKind.BlockUp
        or OperandFieldKind.BlockDown
        or OperandFieldKind.BlockOut
        or OperandFieldKind.BlockIn
        or OperandFieldKind.BitLoad
        or OperandFieldKind.BitStore;

    /// <summary>
    ///  Gets the number of bytes a field encodes as (minimum size for variable-length postbytes, and none for a
    ///  field held in opcode bits, including an <see cref="OperandFieldKind.Extended"/> one, whose extension words
    ///  its codec sizes).
    /// </summary>
    /// <param name="field">The field.</param>
    /// <returns>Its size.</returns>
    public static int FieldSize(OperandFieldKind field) => field switch
    {
        OperandFieldKind.Word
            or OperandFieldKind.Relative16
            or OperandFieldKind.BitLoad
            or OperandFieldKind.BitStore => 2,
        OperandFieldKind.Long => 3,
        OperandFieldKind.DoubleWord => 4,
        OperandFieldKind.ImmediateM or OperandFieldKind.ImmediateX =>
            throw new InvalidOperationException("The field size depends on CPU mode."),
        OperandFieldKind.BitNumber
            or OperandFieldKind.HighBitNumber
            or OperandFieldKind.Restart
            or OperandFieldKind.RestartNumber => 0,
        OperandFieldKind.OpcodeBits
            or OperandFieldKind.SignedOpcodeBits
            or OperandFieldKind.QuickOpcodeBits
            or OperandFieldKind.Extended => 0,
        _ => 1
    };

    /// <summary>
    ///  Gets whether a field is held in bits of an opcode word that a bit-pattern line binds by letter.
    /// </summary>
    /// <param name="field">The field.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsPatternField(OperandFieldKind field) => field is OperandFieldKind.OpcodeBits
        or OperandFieldKind.SignedOpcodeBits
        or OperandFieldKind.QuickOpcodeBits
        or OperandFieldKind.Extended;

    /// <summary>
    ///  Gets whether a field is held in three bits of the last opcode byte rather than in operand bytes; a field in a
    ///  bit pattern's letters is a pattern field instead (see <see cref="IsPatternField"/>).
    /// </summary>
    /// <param name="field">The field.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsOpcodeField(OperandFieldKind field) => field is OperandFieldKind.BitNumber
        or OperandFieldKind.HighBitNumber
        or OperandFieldKind.Restart
        or OperandFieldKind.RestartNumber;

    /// <summary>
    ///  Gets the index of the field held in three bits of the last opcode byte, or -1 when there is none.
    /// </summary>
    public int OpcodeField { get; private init; } = -1;

    /// <summary>
    ///  Gets the lowest of the three opcode bits that hold <see cref="OpcodeField"/>: 5 for a
    ///  <see cref="OperandFieldKind.HighBitNumber"/>, else 3.
    /// </summary>
    internal int OpcodeFieldShift => OpcodeField >= 0 && _fields[OpcodeField] == OperandFieldKind.HighBitNumber ? 5 : 3;

    /// <summary>
    ///  Counts the expression holes in a pattern.
    /// </summary>
    /// <param name="pattern">The pattern.</param>
    /// <returns>The number of <c>{}</c>.</returns>
    public static int HoleCount(string pattern)
    {
        int count = 0;
        int index = pattern.IndexOf("{}", StringComparison.Ordinal);
        while (index >= 0)
        {
            count++;
            index = pattern.IndexOf("{}", index + 2, StringComparison.Ordinal);
        }

        return count;
    }

    /// <summary>
    ///  Gets whether a pattern is literal text with no expression.
    /// </summary>
    /// <param name="pattern">The pattern.</param>
    /// <returns>Whether it has no <c>{}</c>.</returns>
    public static bool IsLiteral(string pattern) => pattern.IndexOf("{}", StringComparison.Ordinal) < 0;

    /// <inheritdoc/>
    public override string ToString() => Name;
}
