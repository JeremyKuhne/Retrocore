// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Assembler;

internal static partial class AssemblyCompiler
{
    private static readonly IsaDecodeState s_ca65DefaultWidths = new(E: false, M: true, X: true);

    private static Dictionary<int, int>? DeclareSmartLayoutSymbols(Dictionary<string, int>? lines, AssemblySymbols? constants) =>
        lines is null || constants is null ? null : lines.ToDictionary(pair => pair.Value, pair => constants.Declare(pair.Key));

    private static (bool PcKnown, bool OutputKnown, bool SizeKnown) Ca65LayoutStability(
        bool outputKnown,
        bool segmentRelative,
        in LayoutStatement statement,
        InstructionSet codes,
        AssemblySymbols constants,
        List<(int Symbol, int Program, int Length, int Line, int Address, ExpressionAddressKind Location)> pending,
        int? previousAddress,
        List<AssemblyError> errors)
    {
        bool sizeKnown;
        switch (statement.Kind)
        {
            case LayoutOperation.LogicalOrigin:
                bool originKnown = !statement.EncodingOperand.IsEmpty
                    && TryCa65LayoutConstant(in statement, statement.EncodingOperand, constants, pending, previousAddress, errors, out long origin)
                    && origin == statement.Address;

                return (originKnown, outputKnown, true);
            case LayoutOperation.Origin or LayoutOperation.DummyStart or LayoutOperation.DummyEnd:
                return (false, false, false);
            case LayoutOperation.Reserve or LayoutOperation.Align:
                ReadOnlyMemory<char> amount = ReserveOperands(statement.EncodingOperand, statement.Line, out _);
                sizeKnown = TryCa65LayoutConstant(in statement, amount, constants, pending, previousAddress, errors, out long count);
                sizeKnown &= statement.Kind == LayoutOperation.Reserve
                    ? count == statement.Size : count == 1 || (segmentRelative ? outputKnown : previousAddress.HasValue);

                break;
            case LayoutOperation.Instruction:
                sizeKnown = ShrinkBytes(in statement, codes) == 0
                    || FixedLiteralAddressSize(in statement, codes, previousAddress.HasValue);

                break;
            default:
                sizeKnown = true;
                break;
        }

        return (previousAddress.HasValue && sizeKnown, outputKnown && sizeKnown, sizeKnown);
    }

    private static bool FixedLiteralAddressSize(in LayoutStatement statement, InstructionSet codes, bool pcKnown)
    {
        if (!statement.HasNarrowForm || !statement.LiteralValue.HasValue || codes.HasOpcodePatterns) { return false; }
        if (pcKnown || !IsBanked(codes)) { return true; }
        for (int form = statement.Form; form >= 0; form = OperandFormMatcher.AvailableNarrowForm(codes, statement.Mnemonic, form))
        {
            OperandForm candidate = codes.Forms[form];
            if (candidate.AddressBank == IsaBankSource.Program || candidate.PointerBank == IsaBankSource.Program)
            {
                return false;
            }
        }

        return true;
    }

    private static bool TryCa65LayoutConstant(
        in LayoutStatement statement,
        ReadOnlyMemory<char> operand,
        AssemblySymbols constants,
        List<(int Symbol, int Program, int Length, int Line, int Address, ExpressionAddressKind Location)> pending,
        int? previousAddress,
        List<AssemblyError> errors,
        out long value)
    {
        if (statement.LiteralValue is long literal)
        {
            value = literal;
            return true;
        }

        ResolveCa65Equates(constants, pending, errors);
        ExpressionEvaluator factor = new(
            operand,
            constants,
            previousAddress.GetValueOrDefault(),
            statement.Line,
            addressAvailable: previousAddress.HasValue);

        try
        {
            return factor.TryEvaluate(out value);
        }
        catch (OverflowException)
        {
            throw new AssemblyError(statement.Line, "Expression overflow.");
        }
    }

    // Evaluate the rewritten operand, but only with constants defined before the instruction.
    private static void TrackCa65Widths(
        AssemblyStatement node,
        int line,
        AssemblySymbols constants,
        List<(int Symbol, int Program, int Length, int Line, int Address, ExpressionAddressKind Location)> pending,
        int? absoluteAddress,
        bool supportsStatus,
        List<AssemblyError> errors,
        List<AssemblyDiagnostic> warnings,
        ref IsaDecodeState widths)
    {
        string? constant = node.Kind is AssemblyStatementKind.Constant or AssemblyStatementKind.Variable ? node.Label : null;
        ReadOnlyMemory<char> operand = node.Operand.Memory;
        int id = AssemblySymbols.Undeclared;
        bool variable = node.Kind == AssemblyStatementKind.Variable;
        if (constant is null)
        {
            if (absoluteAddress is int at
                && node.Label is { } label
                && node.Kind is not (AssemblyStatementKind.LogicalOrigin or AssemblyStatementKind.Section or AssemblyStatementKind.DummyStart))
            {
                constants.SetValue(constants.Declare(label), at, constants.LocationKind);
            }

            if (!supportsStatus || node.Ca65StatusSet is null || operand.IsEmpty || operand.Span[0] != '#') { return; }
            operand = operand[1..];
        }
        else
        {
            id = constants.Declare(variable ? constants.DeclareVersion(constant) : constant);
        }

        ExpressionPrograms programs = constants.Programs;
        int start = programs.Count;
        bool retained = false;
        try
        {
            if (constant is not null)
            {
                if (variable) { ResolveCa65Equates(constants, pending, errors); }
                ExpressionEvaluator equate = new(
                    operand, constants, absoluteAddress.GetValueOrDefault(), line, variable ? null : programs, absoluteAddress.HasValue);

                if (equate.TryEvaluate(out long number, out ExpressionAddressKind kind))
                {
                    constants.SetValue(id, number, kind);
                }
                else if (!variable && (absoluteAddress.HasValue || !equate.ReadsAddress))
                {
                    pending.Add((id, start, programs.Count - start, line, absoluteAddress.GetValueOrDefault(), constants.LocationKind));
                    retained = true;
                }

                if (variable) { constants.Bind(id); }
                return;
            }

            ResolveCa65Equates(constants, pending, errors);
            ExpressionEvaluator evaluator = new(
                operand, constants, absoluteAddress.GetValueOrDefault(), line, addressAvailable: absoluteAddress.HasValue);

            if (!evaluator.TryEvaluate(out long value))
            {
                warnings.Add(new(
                    ".smart cannot track a status mask that is not yet a constant.",
                    node.Location,
                    DocumentationRules.UserWarning));
            }
            else if (node.Ca65StatusSet is bool narrow && value is >= 0 and <= byte.MaxValue)
            {
                widths = widths with
                {
                    M = (value & 0x20) != 0 ? narrow : widths.M,
                    X = (value & 0x10) != 0 ? narrow : widths.X
                };
            }
        }
        catch (AssemblyError failure)
        {
            errors.Add(failure);
        }
        catch (OverflowException)
        {
            errors.Add(new(line, "Expression overflow."));
        }
        finally
        {
            if (!retained) { programs.Truncate(start); }
        }
    }

    private static void ResolveCa65Equates(
        AssemblySymbols constants,
        List<(int Symbol, int Program, int Length, int Line, int Address, ExpressionAddressKind Location)> pending,
        List<AssemblyError> errors)
    {
        ExpressionAddressKind currentLocation = constants.LocationKind;
        bool ca65Sizes = constants.Ca65OperandSizes;
        for (int pass = 0; pass < MaximumLayoutPasses && pending.Count != 0; pass++)
        {
            int count = pending.Count;
            for (int index = pending.Count - 1; index >= 0; index--)
            {
                (int symbol, int program, int length, int line, int address, ExpressionAddressKind location) = pending[index];
                try
                {
                    constants.LocationKind = location;
                    constants.Ca65OperandSizes = false;
                    if (!constants.Programs.TryEvaluate(program, length, constants, address, line, out long value, out ExpressionAddressKind kind))
                    {
                        continue;
                    }

                    constants.SetValue(symbol, value, kind);
                }
                catch (AssemblyError failure)
                {
                    errors.Add(failure);
                }
                catch (OverflowException)
                {
                    errors.Add(new(line, "Expression overflow."));
                }
                finally
                {
                    constants.LocationKind = currentLocation;
                    constants.Ca65OperandSizes = ca65Sizes;
                }

                pending.RemoveAt(index);
            }

            if (pending.Count == count) { break; }
        }
    }
}
