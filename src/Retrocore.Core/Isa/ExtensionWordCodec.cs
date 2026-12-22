// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  Reads, and for an assembler writes, an instruction set's <see cref="OperandFieldKind.Extended"/> fields: bits
///  of an opcode word, and the extension words they select, such as a 68000 effective address and its
///  displacement.
/// </summary>
/// <remarks>
///  <para>
///   A bit-pattern line binds an extended field to letters of its pattern and names the field's class, such as
///   <c>$1=MR:alterable</c>. The class says which modes the instruction allows and what its extension words
///   hold; the codec gives each class name a number when the set is built. The CPU's project supplies the codec,
///   one per instruction set, so a later CPU of a family can read the same classes differently.
///  </para>
/// </remarks>
public abstract class ExtensionWordCodec
{
    /// <summary>
    ///  Gets the codec's required address width, or null if it takes the instruction family's width.
    /// </summary>
    public virtual int? RequiredAddressBits => null;

    /// <summary>
    ///  Gets the number the codec knows a class by.
    /// </summary>
    /// <param name="name">The class name, as a bit-pattern line gives it.</param>
    /// <param name="fieldClass">Receives the number.</param>
    /// <returns>Whether the codec knows the class.</returns>
    public abstract bool TryGetClass(string name, out byte fieldClass);

    /// <summary>
    ///  Gets whether a field's opcode bits are valid in its class, so an opcode word whose bits are not, such as
    ///  an address register where only data is allowed, decodes as another instruction or as none.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="bits">The field's bits, in the order the line binds them.</param>
    /// <returns>Whether they are valid.</returns>
    public abstract bool IsValid(byte fieldClass, uint bits);

    /// <summary>
    ///  Gets the length of the extension words a field takes.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="bits">The field's bits, which <see cref="IsValid"/> accepts.</param>
    /// <param name="extension">
    ///  The bytes from the field's first extension word to the end of the available input. Extension words are
    ///  taken in the order of the form's fields, after any fixed-size operand bytes of the fields before it, or in
    ///  its <see cref="OperandForm.ExtensionOrder"/>.
    /// </param>
    /// <param name="size">Receives the length in bytes, 0 when the field takes none.</param>
    /// <returns>Whether the extension words are valid and present.</returns>
    public abstract bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size);

    /// <summary>
    ///  Gets a decoded field's value: its target or absolute address, an immediate, a displacement word, a register
    ///  list's mask in the CPU's usual register order, or otherwise its bits, as a register's mode and number.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="bits">The field's bits.</param>
    /// <param name="extension">The field's extension words, as many as <see cref="TryGetSize"/> gives.</param>
    /// <param name="extensionAddress">
    ///  The address of the field's first extension word, or of where it would be when the field takes none.
    /// </param>
    /// <returns>
    ///  The value; the disassembler wraps an address that <see cref="GetReference"/> names at the set's address
    ///  width, so the codec need not, but the codec wraps any other address it gives, such as an indexed base.
    /// </returns>
    public abstract uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress);

    /// <summary>
    ///  Gets what a decoded field refers to, which gives an instruction's relative and direct targets.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="bits">The field's bits.</param>
    /// <returns>The kind of address the field's <see cref="Decode"/> value is, if any.</returns>
    public abstract ExtensionReference GetReference(byte fieldClass, uint bits);

    /// <summary>
    ///  Formats a decoded field in native syntax.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="bits">The field's bits.</param>
    /// <param name="extension">The field's extension words, as many as <see cref="TryGetSize"/> gives.</param>
    /// <param name="extensionAddress">
    ///  The address of the field's first extension word, or of where it would be when the field takes none.
    /// </param>
    /// <param name="buffer">The destination.</param>
    /// <param name="length">The write position, advanced past the field.</param>
    public abstract void Format(
        byte fieldClass,
        uint bits,
        ReadOnlySpan<byte> extension,
        uint extensionAddress,
        Span<char> buffer,
        ref int length);

    /// <summary>
    ///  Gets whether <see cref="Format"/>'s text assembles back to a field's extension words, which it does not where
    ///  the text has no way to show bits the CPU ignores.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="bits">The field's bits.</param>
    /// <param name="extension">The field's extension words, as many as <see cref="TryGetSize"/> gives.</param>
    /// <returns>Whether the text keeps every bit of the extension words; true unless a codec says otherwise.</returns>
    public virtual bool IsExact(byte fieldClass, uint bits, ReadOnlySpan<byte> extension) => true;

    /// <summary>
    ///  Gets whether a word in operand text is a register, and so no symbol.
    /// </summary>
    /// <param name="text">The operand text.</param>
    /// <returns>Whether the word is a register.</returns>
    public virtual bool IsRegister(ReadOnlySpan<char> text) => false;

    /// <summary>
    ///  Parses operand text written in the class's syntax into its opcode bits and the one expression the assembler
    ///  must evaluate, if any.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="text">The operand text, as <see cref="Format"/> writes it.</param>
    /// <param name="operand">Receives the parsed operand.</param>
    /// <param name="error">Receives the diagnostic when the text is malformed or the class does not allow it.</param>
    /// <returns>Whether the text parsed.</returns>
    /// <remarks>
    ///  <para>
    ///   A codec that only reads, as for a CPU the assembler does not support, refuses every text.
    ///  </para>
    /// </remarks>
    public virtual bool TryParse(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        error = "This instruction set's operands cannot be assembled.";
        return false;
    }

    /// <summary>
    ///  Gets whether operands take lengths by the values of the constants they name, so that the assembler calls
    ///  <see cref="TryResolve"/> before it lays an instruction out.
    /// </summary>
    public virtual bool SizesByConstants => false;

    /// <summary>
    ///  Writes the values of the constants that operand text names in their place, where the text's length depends on
    ///  them, so that <see cref="TryParse"/> and <see cref="GetSize"/> give the same result from then on.
    /// </summary>
    /// <param name="fieldClass">The class.</param>
    /// <param name="text">The operand text, which <see cref="TryParse"/> accepts.</param>
    /// <param name="constants">Evaluates the constants known at the instruction.</param>
    /// <param name="resolved">Receives the text to use, <paramref name="text"/> itself when nothing changes.</param>
    /// <param name="error">Receives the diagnostic when the text needs a constant it doesn't have.</param>
    /// <returns>Whether the text can be laid out.</returns>
    public virtual bool TryResolve(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        ExtensionConstants constants,
        out ReadOnlyMemory<char> resolved,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        resolved = text;
        error = null;
        return true;
    }

    /// <summary>
    ///  Gets the length of the extension words a parsed field takes, which its text fixes.
    /// </summary>
    /// <param name="operand">An operand <see cref="TryParse"/> gave.</param>
    /// <returns>The length in bytes, 0 when the field takes none.</returns>
    /// <exception cref="NotSupportedException">The codec cannot assemble.</exception>
    public virtual int GetSize(in ExtensionOperand operand) => throw new NotSupportedException();

    /// <summary>
    ///  Encodes a parsed field's opcode bits and extension words.
    /// </summary>
    /// <param name="operand">An operand <see cref="TryParse"/> gave.</param>
    /// <param name="value">The expression's value, or 0 when there is none.</param>
    /// <param name="extensionAddress">
    ///  The address of the field's first extension word, or of where it would be when the field takes none.
    /// </param>
    /// <param name="bits">Receives the field's opcode bits.</param>
    /// <param name="destination">The field's extension words, as many as <see cref="GetSize"/> gives.</param>
    /// <param name="error">Receives the diagnostic when the value does not fit.</param>
    /// <returns>Whether the field encoded.</returns>
    /// <exception cref="NotSupportedException">The codec cannot assemble.</exception>
    public virtual bool TryEncode(
        in ExtensionOperand operand,
        long value,
        uint extensionAddress,
        out uint bits,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error) => throw new NotSupportedException();
}
