// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6502;

namespace Retrocore.Generators;

/// <summary>
///  Generator-only .rom metadata adapter; the shared assembler receives ordinary image options.
/// </summary>
internal sealed class RomDeclaration
{
    /// <summary>
    ///  Gets the generated C# type identifier.
    /// </summary>
    internal string TypeName { get; }

    /// <summary>
    ///  Gets ordinary assembler options.
    /// </summary>
    internal AssemblyOptions Options { get; }

    /// <summary>
    ///  Gets assembly text with metadata blanked but original line positions retained.
    /// </summary>
    internal string Source { get; }

    /// <summary>
    ///  Retains generator metadata separately from ordinary assembler source and image options.
    /// </summary>
    /// <param name="typeName">The qualified generated C# type.</param>
    /// <param name="options">The validated image bounds.</param>
    /// <param name="source">The position-preserving source with .rom metadata blanked.</param>
    private RomDeclaration(string typeName, AssemblyOptions options, string source)
    {
        TypeName = typeName;
        Options = options;
        Source = source;
    }

    /// <summary>
    ///  Extracts and validates exactly one generator metadata directive.
    /// </summary>
    /// <param name="original">Original annotated source.</param>
    /// <returns>Metadata and unchanged-position assembly text.</returns>
    internal static RomDeclaration Read(string original)
    {
        string? name = null;
        AssemblyOptions? options = null;
        char[]? source = null;
        int line = 0;
        int start = 0;
        while (start <= original.Length)
        {
            int end = start;
            while (end < original.Length && original[end] is not ('\r' or '\n'))
            {
                end++;
            }

            ReadOnlyMemory<char> contentMemory = original.AsMemory(start, end - start);
            contentMemory = contentMemory[..AssemblySyntax.WithoutComment(contentMemory.Span).Length].Trim();
            if (RomMetadata.IsDeclaration(contentMemory.Span))
            {
                if (name is not null)
                {
                    throw new AssemblyError(line, "Expected one '.rom Namespace.Type, origin, size' declaration.");
                }

                RomMetadata metadata = RomMetadata.Read(contentMemory, line);
                name = metadata.TypeName;
                options = new(ProcessorVariant.Mos6502, metadata.Origin, metadata.ImageSize);
                // Deleting this line would shift source diagnostics; spaces preserve all original offsets.
                source ??= original.ToCharArray();
                for (int offset = start; offset < end; offset++) { source[offset] = ' '; }
            }

            if (end >= original.Length) { break; }
            start = original[end] == '\r' && end + 1 < original.Length && original[end + 1] == '\n'
                ? end + 2
                : end + 1;

            line++;
        }

        return name is null || options is null || source is null
            ? throw new AssemblyError(line: 0, "Both .rom and .cpu declarations are required.")
            : new(name, options, new string(source));
    }
}
