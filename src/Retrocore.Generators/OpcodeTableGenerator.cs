// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Text;
using Retrocore.Assembler;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Text;

namespace Retrocore.Generators;

/// <summary>
///  Generates allocation-free opcode spans from symbolic definitions and the compilation's enum values.
/// </summary>
[Generator]
public sealed class OpcodeTableGenerator : IIncrementalGenerator
{
    private const int BytesPerRow = 48;
    private const int CharactersPerEncodedByte = 6;

    private static readonly DiagnosticDescriptor s_invalidDefinition = new(
        id: "RCGEN001",
        title: "Invalid opcode definitions",
        messageFormat: "{0}",
        category: "Build",
        defaultSeverity: DiagnosticSeverity.Error,
        isEnabledByDefault: true);

    /// <summary>
    ///  Registers the definition-file and compilation inputs.
    /// </summary>
    /// <param name="context">The incremental generator initialization context.</param>
    public void Initialize(IncrementalGeneratorInitializationContext context)
    {
        IncrementalValueProvider<EquatableArray<AdditionalFileInput>> files = context.AdditionalTextsProvider
            .Where(static file => Path.GetFileName(file.Path).Equals(
                "OpcodeTables.txt",
                StringComparison.OrdinalIgnoreCase))
            .Select(static (file, cancellation) => AdditionalFileInput.From(file, options: null, cancellation))
            .Collect()
            .Select(static (items, _) => new EquatableArray<AdditionalFileInput>(items));

        IncrementalValueProvider<(bool DeclaresOpcodeTable, OpcodeEnumSnapshot Enums)> compilation =
            context.CompilationProvider.Select(static (compilation, _) =>
            {
                // Only the assembly that declares OpcodeTable receives it; machines read the same file for ROM assembly.
                INamedTypeSymbol? table = compilation.GetTypeByMetadataName("Retrocore.Cpu.M6502.OpcodeTable");
                bool declares = table is not null && SymbolEqualityComparer.Default.Equals(table.ContainingAssembly, compilation.Assembly);
                return (declares, declares ? OpcodeEnumSnapshot.Read(compilation) : default);
            });

        context.RegisterSourceOutput(
            files.Combine(compilation),
            static (output, value) => Generate(output, value.Left, value.Right.DeclaresOpcodeTable, value.Right.Enums));
    }

    private static void Generate(
        SourceProductionContext context,
        EquatableArray<AdditionalFileInput> files,
        bool declaresOpcodeTable,
        OpcodeEnumSnapshot enums)
    {
        if (!declaresOpcodeTable)
        {
            return;
        }

        Dictionary<string, OpcodeMap>? maps = ReadMaps(context, files, enums);
        if (maps is not null)
        {
            string description = files[0].Text ?? "";
            context.AddSource("OpcodeTable.g.cs", SourceText.From(Emit(maps, description), Encoding.UTF8));
        }
    }

    /// <summary>
    ///  Reads and validates the canonical opcode definitions shared with the firmware assembler.
    /// </summary>
    /// <param name="context">The diagnostic and cancellation context.</param>
    /// <param name="files">The opcode definition input.</param>
    /// <param name="enums">The value-equatable enum snapshot.</param>
    /// <returns>Validated maps, or null after reporting an input error.</returns>
    internal static Dictionary<string, OpcodeMap>? ReadMaps(
        SourceProductionContext context,
        EquatableArray<AdditionalFileInput> files,
        OpcodeEnumSnapshot enums)
    {
        if (files.Length != 1)
        {
            Error(context, path: null, text: null, line: -1, "Exactly one OpcodeTables.txt additional file is required.");
            return null;
        }

        AdditionalFileInput file = files[0];
        if (file.Text is null)
        {
            Error(context, file.Path, text: null, line: -1, "OpcodeTables.txt could not be read.");
            return null;
        }

        SourceText text = SourceText.From(file.Text);
        if (!enums.IsValid)
        {
            Error(
                context,
                file.Path,
                text,
                line: -1,
                "Instruction and AddressMode must be byte enums with unique values; ProcessorVariant must be an enum.");

            return null;
        }

        Dictionary<string, byte> instructions = new(enums.Instructions.Length, StringComparer.Ordinal);
        foreach (EnumMemberValue entry in enums.Instructions) { instructions.Add(entry.Name, entry.Value); }

        Dictionary<string, byte> modes = new(enums.Modes.Length, StringComparer.Ordinal);
        foreach (EnumMemberValue entry in enums.Modes) { modes.Add(entry.Name, entry.Value); }

        HashSet<string> variants = new(enums.Variants.Values, StringComparer.Ordinal);

        Dictionary<string, OpcodeMap> maps = [with(StringComparer.Ordinal)];
        OpcodeMap? current = null;
        bool description = false;
        for (int lineNumber = 0; lineNumber < text.Lines.Count; lineNumber++)
        {
            context.CancellationToken.ThrowIfCancellationRequested();
            string line = text.Lines[lineNumber].ToString();
            int comment = line.IndexOf('#');
            if (comment >= 0) { line = line[..comment]; }
            line = line.Trim();
            if (line.Length == 0) { continue; }

            if (line.StartsWith("[", StringComparison.Ordinal) && line.EndsWith("]", StringComparison.Ordinal))
            {
                string[] section = line[1..^1].Split(':');
                string name = section[0].Trim();

                // The instruction-set description's own sections are for the assembler (see IsaParser).
                description = name is "isa" or "forms";
                if (description) { continue; }
                if (section.Length > 2 || !variants.Contains(name) || maps.ContainsKey(name))
                {
                    Error(context, file.Path, text, lineNumber, $"Unknown, malformed, or duplicate CPU section '{line}'.");
                    return null;
                }

                current = new OpcodeMap(lineNumber);
                if (section.Length == 2)
                {
                    string baseName = section[1].Trim();
                    if (!maps.TryGetValue(baseName, out OpcodeMap? inherited) || inherited.Defined.Any(defined => !defined))
                    {
                        Error(
                            context,
                            file.Path,
                            text,
                            lineNumber,
                            $"Base section '{baseName}' must appear earlier and define all 256 opcodes.");

                        return null;
                    }

                    inherited.Data.CopyTo(current.Data, index: 0);
                    inherited.Defined.CopyTo(current.Defined, index: 0);
                }

                maps.Add(name, current);
                continue;
            }

            if (description) { continue; }
            string[] entry = line.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries);
            // A trailing 'undocumented' marks an encoding for the assembler and disassembler; the core ignores it.
            if (current is null
                || entry.Length is not (3 or 4)
                || (entry.Length == 4 && entry[3] != "undocumented")
                || entry[0].Length != 2
                || !byte.TryParse(entry[0], NumberStyles.HexNumber, CultureInfo.InvariantCulture, out byte code))
            {
                Error(
                    context,
                    file.Path,
                    text,
                    lineNumber,
                    "Expected a CPU section followed by 'XX Instruction AddressMode [undocumented]' entries.");

                return null;
            }

            if (current.Overridden[code])
            {
                Error(context, file.Path, text, lineNumber, $"Opcode {code:X2} is defined more than once in this section.");
                return null;
            }

            if (!instructions.TryGetValue(entry[1], out byte instruction) || !modes.TryGetValue(entry[2], out byte mode))
            {
                Error(context, file.Path, text, lineNumber, $"Unknown Instruction or AddressMode in '{line}'.");
                return null;
            }

            int offset = code * InstructionEncoding.PackedOpcodeSize;
            current.Data[offset] = code;
            current.Data[offset + InstructionEncoding.AddressModeFieldOffset] = mode;
            current.Data[offset + InstructionEncoding.InstructionFieldOffset] = instruction;
            current.Defined[code] = true;
            current.Overridden[code] = true;
        }

        foreach (string variant in enums.Variants)
        {
            if (!maps.TryGetValue(variant, out OpcodeMap? map))
            {
                Error(context, file.Path, text, line: -1, $"CPU section '{variant}' is missing.");
                return null;
            }

            int missing = Array.FindIndex(map.Defined, defined => !defined);
            if (missing >= 0)
            {
                Error(context, file.Path, text, map.Line, $"CPU section '{variant}' is missing opcode {missing:X2}.");
                return null;
            }
        }

        return maps;
    }

    private static string Emit(Dictionary<string, OpcodeMap> maps, string description)
    {
        const string HexDigits = "0123456789ABCDEF";
        int capacity = checked(512 + description.Length + (maps.Count * (InstructionEncoding.OpcodeCount * InstructionEncoding.PackedOpcodeSize * CharactersPerEncodedByte + 256)));
        DefaultInterpolatedStringHandler source = new(capacity, formattedCount: 0, CultureInfo.InvariantCulture);
        source.AppendLiteral("// <auto-generated/>\n"
            + "// Copyright (c) 2025 Jeremy W Kuhne\n"
            + "// SPDX-License-Identifier: MIT\n"
            + "// See LICENSE file in the project root for full license information\n\n"
            + "namespace Retrocore.Cpu.M6502;\n\n"
            + "internal static partial class OpcodeTable\n"
            + "{\n");

        foreach (KeyValuePair<string, OpcodeMap> map in maps.OrderBy(pair => pair.Key, StringComparer.Ordinal))
        {
            source.AppendLiteral("    private static global::System.ReadOnlySpan<byte> ");
            source.AppendFormatted(map.Key);
            source.AppendLiteral(" =>\n    [\n");
            byte[] data = map.Value.Data;
            for (int row = 0; row < 16; row++)
            {
                source.AppendLiteral("        ");
                int start = row * BytesPerRow;
                int end = start + BytesPerRow;
                for (int index = start; index < end; index++)
                {
                    if (index != start) { source.AppendLiteral(", "); }
                    byte value = data[index];
                    source.AppendLiteral("0x");
                    source.AppendFormatted(HexDigits[value >> 4]);
                    source.AppendFormatted(HexDigits[value & 15]);
                }

                source.AppendLiteral(row == 15 ? "\n" : ",\n");
            }

            source.AppendLiteral("    ];\n\n");
        }

        // The whole file, for the instruction-set description the assembler and tools parse at run time.
        source.AppendLiteral("    internal const string DescriptionText = @\"");
        source.AppendFormatted(description.Replace("\"", "\"\""));
        source.AppendLiteral("\";\n}");
        return source.ToStringAndClear();
    }

    private static void Error(
        SourceProductionContext context,
        string? path,
        SourceText? text,
        int line,
        string message)
    {
        Location location = Location.None;
        if (path is not null && text is not null)
        {
            TextSpan span = text.Lines[Math.Max(line, 0)].Span;
            location = Location.Create(path, span, text.Lines.GetLinePositionSpan(span));
        }

        context.ReportDiagnostic(Diagnostic.Create(s_invalidDefinition, location, message));
    }

}
