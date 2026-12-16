// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Assembler;

/// <summary>
///  The assembler's checks of the code it laid out, which give warnings rather than errors: what assembles but is
///  likely a mistake on the CPU it runs on.
/// </summary>
internal static class AssemblyWarnings
{
    /// <summary>
    ///  Checks the laid-out statements.
    /// </summary>
    /// <param name="statements">The statements with their final addresses and sizes.</param>
    /// <param name="sections">The sections, whose bytes the statements index.</param>
    /// <returns>The warnings, in statement order.</returns>
    internal static IEnumerable<AssemblyDiagnostic> Check(
        IReadOnlyList<AssemblySourceMapEntry> statements,
        IReadOnlyList<AssemblySection> sections)
    {
        foreach (AssemblySourceMapEntry statement in statements)
        {
            if (IndirectPageWrap(statement, sections) is { } pointer)
            {
                yield return new(
                    $"JMP (${pointer:X4}) reads its target's high byte from ${pointer & 0xFF00:X4} on the NMOS 6502, not from ${(pointer + 1) & 0xFFFF:X4}.",
                    statement.Location,
                    DocumentationRules.IndirectPageWrap);
            }
        }
    }

    /// <summary>
    ///  Gets warnings without the repeats of one, as a <c>.repeat</c> body or a file included twice gives: the same rule
    ///  and message at the same place, from the same macro invocations. Where a file was included from does not tell
    ///  them apart, as each is the same line to fix.
    /// </summary>
    /// <param name="warnings">The warnings, in order.</param>
    /// <returns>Each the first time.</returns>
    internal static IEnumerable<AssemblyDiagnostic> Distinct(IEnumerable<AssemblyDiagnostic> warnings)
    {
        HashSet<string> seen = [with(StringComparer.Ordinal)];
        foreach (AssemblyDiagnostic warning in warnings)
        {
            System.Text.StringBuilder key = new($"{warning.Rule}\u0000{warning.Message}");
            for (AssemblyLocation? at = warning.Location; at is not null; at = at.ExpandedFrom)
            {
                key.Append($"\u0000{at.Path}:{at.Line}:{at.Column}");
                if (!at.IsMacroExpansion) { break; }
            }

            if (seen.Add(key.ToString())) { yield return warning; }
        }
    }

    // The pointer of an indirect JMP whose two bytes straddle a page, on a CPU that reads the second from the start
    // of the first's page, as the NMOS 6502 does; null for any other statement.
    private static int? IndirectPageWrap(AssemblySourceMapEntry statement, IReadOnlyList<AssemblySection> sections)
    {
        if (statement.Size != 3
            || statement.InstructionSet is not { IndirectPageWrap: true }
            || statement.AddressMode != "AbsoluteIndirect"
            || statement.Operation != "JMP"
            || statement.Section < 0
            || statement.Section >= sections.Count)
        {
            return null;
        }

        ReadOnlySpan<byte> bytes = sections[statement.Section].Bytes.Span;
        if (statement.Offset + 2 >= bytes.Length) { return null; }
        int pointer = bytes[statement.Offset + 1] | (bytes[statement.Offset + 2] << 8);
        return (pointer & 0xFF) == 0xFF ? pointer : null;
    }
}
