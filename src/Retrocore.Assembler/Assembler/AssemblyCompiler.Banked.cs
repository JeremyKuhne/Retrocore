// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

internal static partial class AssemblyCompiler
{
    private static bool IsBanked(InstructionSet set) => set.PcWrapBits < set.AddressBits;

    private static uint PcMask(InstructionSet set) => uint.MaxValue >> (32 - set.PcWrapBits);

    private static void SetLocationKind(AssemblySymbols symbols, InstructionSet set)
    {
        if (!symbols.BankPcWidth.HasValue) { return; }
        symbols.LocationKind = IsBanked(set) ? new(1 << set.PcWrapBits) : ExpressionAddressKind.Qualified;
    }

    /// <summary>
    ///  Checks a banked export candidate with the same width selection and emitter used for assembly.
    /// </summary>
    /// <param name="set">The selected instruction set.</param>
    /// <param name="matcher">The set's operand matcher.</param>
    /// <param name="encoding">The decoded encoding ID.</param>
    /// <param name="operand">The candidate operand text.</param>
    /// <param name="symbols">The final label and equate values.</param>
    /// <param name="firstPassSymbols">The symbols known at this point on the first pass.</param>
    /// <param name="address">The instruction's logical address.</param>
    /// <param name="scratch">Reusable space for the encoded candidate.</param>
    /// <param name="expected">The original instruction bytes.</param>
    /// <returns>Whether the spelling preserves the original form and bytes.</returns>
    internal static bool MatchesBankedExportedOperand(
        InstructionSet set,
        OperandFormMatcher matcher,
        int encoding,
        ReadOnlyMemory<char> operand,
        AssemblySymbols symbols,
        AssemblySymbols firstPassSymbols,
        int address,
        byte[] scratch,
        ReadOnlySpan<byte> expected)
    {
        IsaEncoding decoded = set.Encodings[encoding];
        if (set.Exclusion(decoded.Mnemonic) is not null) { return false; }

        LayoutStatement statement = new(0, label: null, LayoutOperation.Instruction, operand)
        {
            Mnemonic = decoded.Mnemonic,
            Encoding = encoding,
            Size = expected.Length,
            Address = address
        };

        ClassifyOperand(set, matcher, ref statement);
        if (statement.Form == OperandFormMatcher.NoForm) { return false; }
        int finalProgram = symbols.Programs.Count;
        int firstProgram = firstPassSymbols.Programs.Count;
        try
        {
            LayoutStatement first = statement;
            if (SelectBankedForm(set, matcher, ref first, firstPassSymbols, address, allowShrink: true) != decoded.Form
                || SelectBankedForm(set, matcher, ref statement, symbols, address, allowShrink: true) != decoded.Form)
            {
                return false;
            }

            Emit(in statement, set, matcher, symbols, scratch);
            return expected.SequenceEqual(scratch.AsSpan(0, expected.Length));
        }
        catch (AssemblyError)
        {
            return false;
        }
        finally
        {
            symbols.Programs.Truncate(finalProgram);
            firstPassSymbols.Programs.Truncate(firstProgram);
        }
    }

    // Width selection never changes the mnemonic. In particular JSR and JSL save different return frames.
    private static int SelectBankedForm(
        InstructionSet set,
        OperandFormMatcher matcher,
        ref LayoutStatement statement,
        AssemblySymbols symbols,
        int address,
        bool allowShrink)
    {
        int form = statement.Form;
        if (statement.ForcesZeroPage || statement.ForcesAbsolute || statement.ForcesLong)
        {
            return ForcedBankedForm(set, in statement);
        }

        if (!statement.HasNarrowForm) { return form; }

        ReadOnlyMemory<char> expression = matcher.Expression(statement.EncodingOperand, form);
        bool known = TryLayoutValue(ref statement, expression, symbols, address, out long value, out ExpressionAddressKind kind);
        if (statement.SourceOrder && statement.Encoding is { } first) { return set.Encodings[first].Form; }
        if (!known) { return form; }

        int minimumSize = !allowShrink && statement.Encoding is { } previous ? set.Forms[set.Encodings[previous].Form].Size : 0;
        while (OperandFormMatcher.AvailableNarrowForm(set, statement.Mnemonic, form) is int narrow and >= 0)
        {
            OperandForm candidate = set.Forms[narrow];
            long operand = value;
            if (candidate.Size < minimumSize
                || BankedOperandError(
                    set, candidate, 0, address, kind, forcesAbsolute: false, forcesZeroPage: false, ref operand) is not null
                || !FitsNarrowOperand(OperandForm.FieldSize(candidate.Field(0)), operand))
            {
                break;
            }

            form = narrow;
        }

        return form;
    }

    private static int ForcedBankedForm(InstructionSet set, in LayoutStatement statement)
    {
        if ((statement.ForcesZeroPage && (statement.ForcesAbsolute || statement.ForcesLong))
            || (statement.ForcesAbsolute && statement.ForcesLong))
        {
            throw new AssemblyError(statement.Line, "Conflicting address width selectors.");
        }

        OperandFieldKind field = (statement.ForcesZeroPage, statement.ForcesAbsolute) switch
        {
            (true, _) => OperandFieldKind.Byte,
            (_, true) => OperandFieldKind.Word,
            _ => OperandFieldKind.Long
        };

        int form = statement.Form;
        while (form != OperandFormMatcher.NoForm && form >= 0 && set.Has(statement.Mnemonic, form))
        {
            OperandForm candidate = set.Forms[form];
            if (candidate.FieldCount == 1
                && candidate.Field(0) == field
                && (field != OperandFieldKind.Byte || candidate.IsNarrow)
                && (field == OperandFieldKind.Byte || candidate.IsBankQualified))
            {
                return form;
            }

            form = OperandFormMatcher.AvailableNarrowForm(set, statement.Mnemonic, form);
        }

        string error = field switch
        {
            OperandFieldKind.Byte => "Forced zero-page addressing requires a zero-page address form.",
            OperandFieldKind.Word => "Forced absolute addressing requires an absolute address form.",
            _ => "Forced long addressing requires a long address form."
        };

        throw new AssemblyError(statement.Line, error);
    }

    // Normalize only what the encoded field can retain. See WDC W65C816S data sheet §3 for the bank sources.
    private static string? BankedOperandError(
        InstructionSet set,
        OperandForm form,
        int fieldIndex,
        int address,
        ExpressionAddressKind kind,
        bool forcesAbsolute,
        bool forcesZeroPage,
        ref long value)
    {
        OperandFieldKind field = form.Field(fieldIndex);
        // The form's bank metadata describes its leading address or a relative target, not trailing values.
        if (fieldIndex != 0 && field is not (OperandFieldKind.Relative8 or OperandFieldKind.Relative16))
        {
            return null;
        }

        bool qualified = kind != ExpressionAddressKind.Scalar;
        if (fieldIndex == 0 && qualified && form.IsRegisterRelative && !forcesZeroPage)
        {
            return "A bank-qualified address cannot be used as an implicit register-relative offset.";
        }

        IsaBankSource bank = fieldIndex == 0 && form.Role == OperandRole.Pointer ? form.PointerBank : form.AddressBank;
        uint pcMask = PcMask(set);
        uint bankMask = set.AddressMask & ~pcMask;
        switch (bank)
        {
            case IsaBankSource.Program
                when field is OperandFieldKind.Byte or OperandFieldKind.Word or OperandFieldKind.Relative8 or OperandFieldKind.Relative16:
                if (value < 0 || (ulong)value > set.AddressMask)
                {
                    return "Program-bank target is outside the CPU address range.";
                }

                if ((qualified || value > pcMask) && (value & bankMask) != (address & bankMask))
                {
                    return "Program-bank target is outside the current PBR bank.";
                }

                value &= pcMask;
                break;
            case IsaBankSource.Zero when field is OperandFieldKind.Word or OperandFieldKind.Relative8 or OperandFieldKind.Relative16:
                if (value < 0 || (ulong)value > set.AddressMask)
                {
                    return "Bank-zero operand is outside the CPU address range.";
                }

                if (value > pcMask) { return "Operand is outside bank zero."; }
                break;
            case IsaBankSource.Data when field == OperandFieldKind.Word:
                if (forcesAbsolute)
                {
                    if (value < 0 || (ulong)value > set.AddressMask)
                    {
                        return "Data-bank operand is outside the CPU address range.";
                    }

                    value &= ushort.MaxValue;
                }
                else if (qualified || value > ushort.MaxValue)
                {
                    return "A bank-qualified address requires a long operand or an explicit absolute width.";
                }

                break;
        }

        return null;
    }
}
