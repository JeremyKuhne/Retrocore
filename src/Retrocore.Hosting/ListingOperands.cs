// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  The addresses that a listing gives instruction operands, and the labels it names them by.
/// </summary>
internal static class ListingOperands
{
    /// <summary>
    ///  The direct page where it is not known, as in a file.
    /// </summary>
    public const int UnknownPage = -1;

    /// <summary>
    ///  Gets the address an instruction's operand names, for going there: a memory or pointer operand, a branch's
    ///  target, a target the opcode implies, as <c>RST $08</c> has, or a postbyte's pointer or PC-relative address.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="directPage">
    ///  The page a one-byte memory operand is an offset in, as the 6809's DP gives; null for a CPU without one, or
    ///  <see cref="UnknownPage"/> where it is not known, where such an operand names no address.
    /// </param>
    /// <returns>
    ///  The target, null for values, registers and offsets from a register; and the value the instruction's text
    ///  shows for it, the target itself, a direct-page operand's offset, or -1 for an implied target.
    /// </returns>
    public static (int? Target, int? Shown) OperandAddress(in DisassembledInstruction instruction, int? directPage)
    {
        OperandForm form = instruction.Form;
        int? target;
        if (instruction.InstructionSet.HasOpcodePatterns)
        {
            // An ext field says itself whether it is an address; where two are, as in the 68000's
            // MOVE.L [$016A].W,[$010000], a branch's or PC-relative target or else the first is the one to go to.
            uint? address = instruction.RelativeTarget ?? instruction.DirectTarget;
            for (int index = 0; address is null && index < form.FieldCount; index++)
            {
                if (instruction.GetExtensionReference(index) == ExtensionReference.None) { continue; }
                address = instruction.Field(index);
            }

            return ((int?)address, (int?)address);
        }

        if (form.FieldCount == 0)
        {
            // An opcode that implies its target, as the 8080's RST 1 does for $0008: the text may show the target
            // or a number for it, which -1 says.
            return ((int?)instruction.DirectTarget, instruction.DirectTarget is null ? null : -1);
        }
        else if (form.HasPostbyte)
        {
            if (directPage is { } dp && form.Field(form.AddressField) is OperandFieldKind.BitLoad or OperandFieldKind.BitStore)
            {
                int low = (int)instruction.Operand;
                return dp < 0 ? (null, null) : ((dp << 8) | low, low);
            }

            target = instruction.PostbyteReference == PostbyteReference.None ? null : (int)instruction.Operand;
        }
        else if ((int?)instruction.RelativeTarget is { } relative) { target = relative; }
        else if (form.IsRegisterRelative) { return (null, null); }
        else if (form.IsBankQualified)
        {
            uint? known = instruction.DirectTarget ?? instruction.MemoryOperandAddress();
            return known is uint address ? ((int)address, (int)instruction.Operand) : (null, null);
        }
        else if (form.Role == OperandRole.None)
        {
            // A restart's text gives its number or its address, as RST 1 and RST $08 do.
            return ((int?)instruction.DirectTarget, instruction.DirectTarget is null ? null : -1);
        }
        else if (directPage is { } page && form.Field(form.AddressField) == OperandFieldKind.Byte)
        {
            int offset = (int)instruction.Operand & 0xFF;
            return page < 0 ? (null, null) : ((page << 8) | offset, offset);
        }
        else { target = (int)instruction.Operand; }

        return (target, target);
    }

    /// <summary>
    ///  Gets an instruction's text with the addresses its operands name given by their labels: the one that
    ///  <see cref="OperandAddress"/> gives, or each ext field's, as the 68000's
    ///  <c>MOVE.L [Ticks].W,[Start]</c>.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="directPage">The direct page, as <see cref="OperandAddress"/> takes it.</param>
    /// <param name="names">The labels by address.</param>
    /// <param name="applies">Whether the names apply at an address, or null where they apply at any.</param>
    /// <returns>The text, with the labels there are.</returns>
    public static string Named(
        in DisassembledInstruction instruction,
        int? directPage,
        SortedDictionary<int, string> names,
        Func<int, bool>? applies = null)
    {
        if (!instruction.InstructionSet.HasOpcodePatterns)
        {
            (int? target, int? shown) = OperandAddress(instruction, directPage);
            string plain = instruction.ToString();
            return target is { } only && applies?.Invoke(only) == false ? plain : Named(plain, target, shown, names);
        }

        // Each ext field's own text, as an immediate or an offset from a register, such as #$016A or [$016A,A0], can
        // have the value of an address beside it; from the last back, so that the ranges before it hold.
        int count = instruction.Form.FieldCount;
        Span<char> buffer = stackalloc char[Disassembler.InstructionTextBufferSize];
        Span<Range> fields = stackalloc Range[count];
        if (!Disassembler.TryFormat(in instruction, buffer, out int length, fields)) { return instruction.ToString(); }
        string text = buffer[..length].ToString();
        for (int index = count - 1; index >= 0; index--)
        {
            if (instruction.GetExtensionReference(index) == ExtensionReference.None) { continue; }
            int address = (int)instruction.Field(index);
            if (applies?.Invoke(address) == false || !names.TryGetValue(address, out string? name)) { continue; }
            (int start, int size) = fields[index].GetOffsetAndLength(text.Length);
            int number = text.IndexOf('$', start, size);
            if (number < 0) { continue; }
            int after = number + 1;
            while (after < start + size && char.IsAsciiHexDigit(text[after])) { after++; }
            text = string.Concat(text.AsSpan(0, number), name, text.AsSpan(after));
        }

        return text;
    }

    /// <summary>
    ///  Gets an instruction's text with the address its operand names given by its label, as <c>LDA Keyboard</c> for
    ///  <c>LDA $C000</c>.
    /// </summary>
    /// <param name="text">The instruction's text.</param>
    /// <param name="target">The address the operand names.</param>
    /// <param name="shown">
    ///  The value the text shows for it, which the label replaces; -1 where an opcode implies the target, whose text
    ///  may show the target or a number for it, as <c>RST 1</c> does.
    /// </param>
    /// <param name="names">The labels by address.</param>
    /// <returns>The text, with the label where there is one.</returns>
    public static string Named(string text, int? target, int? shown, SortedDictionary<int, string> names)
    {
        if (target is not { } address || shown is not { } written || !names.TryGetValue(address, out string? name))
        {
            return text;
        }

        // From the last operand back, as a branch's destination comes last, after the byte a 65C02 bit branch tests,
        // which can have the same value.
        for (int position = text.LastIndexOf('$'); position >= 0; position = position == 0 ? -1 : text.LastIndexOf('$', position - 1))
        {
            int digits = position + 1;
            while (digits < text.Length && char.IsAsciiHexDigit(text[digits])) { digits++; }
            if (digits > position + 1
                && int.TryParse(text.AsSpan(position + 1, digits - position - 1), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out int value)
                && value == (written < 0 ? address : written))
            {
                return string.Concat(text.AsSpan(0, position), name, text.AsSpan(digits));
            }
        }

        // A plain number alone after the mnemonic, as the 8080's RST 1 gives for an implied target, is replaced too.
        int space = text.IndexOf(' ');
        string operand = space > 0 ? text[(space + 1)..].Trim() : "";
        bool number = operand.Length != 0 && operand.All(char.IsAsciiDigit);
        if (number && (written < 0 || operand == written.ToString(CultureInfo.InvariantCulture)))
        {
            return string.Concat(text.AsSpan(0, space + 1), name);
        }

        return text;
    }
}
