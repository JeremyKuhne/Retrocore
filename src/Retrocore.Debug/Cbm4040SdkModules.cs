// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore;

namespace Retrocore.Debug;

/// <summary>
///  Assembles the SDK's sources for the Commodore 4040's ROMs, in <c>Ieee488</c>: the DOS processor's DOS 2.0
///  (<c>Dos4040.asm</c>), the controller's 901466-04 (<c>Controller4040.asm</c>) and the GCR PROM, 901467
///  (<c>GcrProm.asm</c>).
/// </summary>
/// <remarks>
///  <para>
///   One DOS source gives both of DOS 2.0's revisions, chosen by its <c>REVISION</c> symbol: 1 for 901468-11 to -13,
///   2 for 901468-14 to -16, which MAME's <c>c4040</c> set loads by default.
///  </para>
/// </remarks>
internal static class Cbm4040SdkModules
{
    /// <summary>
    ///  The address the DOS starts at, in the DOS processor's map.
    /// </summary>
    internal const int DosOrigin = 0xD000;

    /// <summary>
    ///  The DOS's size: three 4K ROMs.
    /// </summary>
    internal const int DosSize = 0x3000;

    /// <summary>
    ///  The address the controller's ROM starts at, in the controller's map.
    /// </summary>
    internal const int ControllerOrigin = 0xFC00;

    /// <summary>
    ///  The controller's ROM's size.
    /// </summary>
    internal const int ControllerSize = 0x400;

    /// <summary>
    ///  The GCR PROM's size.
    /// </summary>
    internal const int GcrSize = 0x800;

    /// <summary>
    ///  The DOS 2.0 revisions the source builds: 1 and 2.
    /// </summary>
    internal static readonly int[] Revisions = [1, 2];

    /// <summary>
    ///  Gets the drives' sources' directory beside the debug host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Pet", "Ieee488");

    /// <summary>
    ///  Gets whether a directory holds the 4040's sources.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <returns>Whether it does.</returns>
    internal static bool HasSources(string directory) =>
        s_roots.All(root => File.Exists(Path.Join(directory, root)));

    // The sources each build starts from.
    private static readonly string[] s_roots = ["Dos4040.asm", "Controller4040.asm", "GcrProm.asm"];

    /// <summary>
    ///  Assembles the DOS, <c>$D000-$FFFF</c>.
    /// </summary>
    /// <param name="directory">The drives' sources' directory.</param>
    /// <param name="revision">DOS 2.0's revision, 1 or 2.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The source has no such build.</exception>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDos(string directory, int revision)
    {
        if (!Revisions.Contains(revision))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), "The DOS builds revisions 1 and 2 of DOS 2.0.");
        }

        return Assemble(Path.Join(directory, "Dos4040.asm"), DosOrigin, DosSize, revision);
    }

    /// <summary>
    ///  Assembles the controller's ROM, 901466-04, <c>$FC00-$FFFF</c>.
    /// </summary>
    /// <param name="directory">The drives' sources' directory.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleController(string directory) =>
        Assemble(Path.Join(directory, "Controller4040.asm"), ControllerOrigin, ControllerSize, revision: null);

    /// <summary>
    ///  Assembles the GCR PROM, 901467.
    /// </summary>
    /// <param name="directory">The drives' sources' directory.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleGcr(string directory) =>
        Assemble(Path.Join(directory, "GcrProm.asm"), origin: 0, GcrSize, revision: null);

    /// <summary>
    ///  Builds a 4040's ROMs from the sources, byte-identical to the chips.
    /// </summary>
    /// <param name="revision">DOS 2.0's revision: 2, MAME's default, or 1.</param>
    /// <param name="directory">The drives' sources' directory, or null for the copy beside the debug host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The source has no such revision.</exception>
    /// <exception cref="IOException">A source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Cbm4040Roms BuildRoms(int revision = 2, string? directory = null)
    {
        string folder = directory ?? RomDirectory;
        return new(
            AssembleDos(folder, revision).Sections[0].Bytes.Span,
            AssembleController(folder).Sections[0].Bytes.Span,
            AssembleGcr(folder).Sections[0].Bytes.Span);
    }

    // Assembles a root, with REVISION predefined when given.
    private static AssemblyResult Assemble(string path, int origin, int size, int? revision)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> symbols = [];
        if (revision is { } value) { symbols["REVISION"] = value; }
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblySource source = new(File.ReadAllText(full), full);
        AssemblyResult result = new Assembler.Assembler().Assemble(source, options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
