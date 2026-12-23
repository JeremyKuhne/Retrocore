// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Media;

namespace Retrocore.Pascal;

/// <summary>
///  Disassembles the procedures of a p-System IV.0 code file: p-code with the names of the segments it calls, its
///  strings and its case tables, and the TMS 9900's native code.
/// </summary>
/// <param name="file">The code file.</param>
public sealed class PSystemDisassembler(PSystemCodeFile file)
{
    /// <summary>
    ///  Disassembles a procedure.
    /// </summary>
    /// <param name="segment">Its segment.</param>
    /// <param name="procedure">The procedure.</param>
    /// <returns>Its instructions, to the end of a native procedure's space or the p-code that returns.</returns>
    /// <exception cref="InvalidDataException">The code is not p-code.</exception>
    public IReadOnlyList<PSystemLine> Disassemble(PSystemSegment segment, PSystemProcedure procedure)
    {
        ArgumentNullException.ThrowIfNull(segment);
        ArgumentNullException.ThrowIfNull(procedure);
        List<PSystemLine> lines = [];
        int at = procedure.Entry;
        if (procedure.IsNative)
        {
            Native(segment, at, procedure.End, lines);
            return lines;
        }

        while (at < procedure.End)
        {
            PSystemInstruction instruction = PSystemPcode.Decode(Read, at)
                ?? throw new InvalidDataException(
                    $"{segment.Name}.{procedure.Number} has ${Read(at):X2} at ${at:X4}, which is not a p-code.");

            string comment = instruction.Opcode.Mnemonic == "LCO"
                ? Characters(segment, instruction.Operands[0], PSystemPcode.Decode(Read, at + instruction.Length))
                : Comment(segment, instruction);

            lines.Add(new(at, instruction.ToString(), comment));
            if (at >= procedure.Exit && instruction.Opcode.Mnemonic == "RPU") { break; }

            at += instruction.Length;
            if (instruction.Opcode.Mnemonic == "NAT" && at < procedure.Exit)
            {
                // Native code can go back to p-code, but nothing says where.
                Native(segment, at, procedure.Exit, lines);
                at = procedure.Exit;
            }
        }

        return lines;

        byte Read(int offset) => (uint)offset < (uint)segment.Code.Length
            ? segment.Code.Span[offset]
            : throw new InvalidDataException($"{segment.Name}.{procedure.Number} runs past the end of its segment.");
    }

    private static void Native(PSystemSegment segment, int start, int end, List<PSystemLine> lines)
    {
        if (segment.MachineType != PSystemMachineType.Tms9900)
        {
            lines.Add(new(start, $".res {end - start}", $"native code, {segment.MachineType}"));
            return;
        }

        // The TMS 9900 takes its instructions from even addresses.
        InstructionSet set = CpuCatalog.Get("tms9900");
        ReadOnlySpan<byte> code = segment.Code.Span[..end];
        for (int at = (start + 1) & ~1; at < end;)
        {
            if (!Disassembler.TryDecode(code[at..], (uint)at, set, out DisassembledInstruction instruction))
            {
                // The next instruction is at the next word.
                int length = Math.Min(2, end - at);
                string second = length == 1 ? "" : $", ${code[at + 1]:X2}";
                lines.Add(new(at, $".byte ${code[at]:X2}{second}", ""));
                at += length;
                continue;
            }

            int size = instruction.Size;
            bool relocated = Enumerable.Range(at, size).Any(segment.Relocations.Contains);
            lines.Add(new(at, instruction.ToString(), relocated ? "relocated" : ""));
            at += size;
        }
    }

    private string Comment(PSystemSegment segment, PSystemInstruction instruction)
    {
        string mnemonic = instruction.Opcode.Mnemonic;
        IReadOnlyList<int> operands = instruction.Operands;
        return mnemonic switch
        {
            "CXL" or "CXG" => Call(operands[0], operands[1]),
            "CXI" => Call(operands[0], operands[2]),
            _ when mnemonic.StartsWith("SCXG", StringComparison.Ordinal) => Call(mnemonic[4] - '0', operands[0]),
            "XJP" => Cases(segment, operands[0], instruction.Offset + instruction.Length),
            _ => ""
        };

        string Call(int number, int procedure) => file.NameOf(segment, number) is { } name ? $"{name}.{procedure}" : "";
    }

    // The constant at an offset in words, when it is characters. It is a packed array when the next p-code takes one:
    // of the words MOV moves or the bytes EQBYT, LEBYT or GEBYT compares. Otherwise it is taken for a string, which
    // has its length first.
    private static string Characters(PSystemSegment segment, int offset, PSystemInstruction? next)
    {
        int at = segment.Constants + (offset * 2);
        ReadOnlySpan<byte> code = segment.Code.Span;
        if (segment.Constants == 0 || at >= code.Length) { return ""; }

        int? array = next?.Opcode.Mnemonic switch
        {
            "MOV" => next.Operands[1] * 2,
            "EQBYT" or "LEBYT" or "GEBYT" => next.Operands[2],
            _ => null
        };

        int start = array is null ? at + 1 : at;
        int length = array ?? code[at];
        if (length == 0 || start + length > code.Length) { return ""; }

        ReadOnlySpan<byte> text = code.Slice(start, length);
        return text.ContainsAnyExceptInRange((byte)' ', (byte)'~')
            ? ""
            : $"'{System.Text.Encoding.ASCII.GetString(text).Replace("'", "''", StringComparison.Ordinal)}'";
    }

    // A case table: its lowest and highest values, then for each a jump from the p-code after the XJP. A jump of 0 is
    // a value the CASE doesn't have.
    private static string Cases(PSystemSegment segment, int offset, int next)
    {
        int at = segment.Constants + (offset * 2);
        if (segment.Constants == 0 || segment.Word(at) is not { } first || segment.Word(at + 2) is not { } last)
        {
            return "";
        }

        List<string> cases = [];
        for (int value = (short)first; value <= (short)last; value++)
        {
            at += 2;
            if (segment.Word(at + 2) is not { } jump) { return ""; }
            if (jump != 0) { cases.Add($"{value}: ${next + (short)jump:X4}"); }
        }

        return string.Join(", ", cases);
    }
}
