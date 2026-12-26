// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore;

namespace Retrocore.Hosting;

/// <summary>
///  Assembles the SDK's sources for the Commodore 4040's and 2040's ROMs, in <c>Ieee488</c>: the DOS processor's
///  DOS 2.0 (<c>Dos4040.asm</c>) and DOS 1.2 (<c>Dos2040.asm</c>), the controller's 901466-04 and 901466-01
///  (<c>Controller.asm</c>) and the GCR PROM, 901467 (<c>GcrProm.asm</c>), which both drives carry.
/// </summary>
/// <remarks>
///  <para>
///   One DOS source gives both of DOS 2.0's revisions, chosen by its <c>REVISION</c> symbol: 1 for 901468-11 to -13,
///   2 for 901468-14 to -16, which MAME's <c>c4040</c> set loads by default. The controller's source gives either
///   drive's ROM, chosen by its <c>MODEL</c> symbol, 4040 or 2040.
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
    ///  The address DOS 1.2 starts at, in the 2040's DOS processor's map: its first socket, UJ1 at <c>$D000</c>, is empty.
    /// </summary>
    internal const int Dos12Origin = 0xE000;

    /// <summary>
    ///  DOS 1.2's size: two 4K ROMs.
    /// </summary>
    internal const int Dos12Size = 0x2000;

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
    ///  Gets the drives' sources' directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Pet", "Ieee488");

    /// <summary>
    ///  Gets whether a directory holds a drive's sources.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <param name="model">The drive: <c>4040</c> or <c>2040</c>.</param>
    /// <returns>Whether it does.</returns>
    internal static bool HasSources(string directory, string model = "4040") =>
        File.Exists(Path.Join(directory, model == "2040" ? "Dos2040.asm" : "Dos4040.asm"))
            && s_roots.All(root => File.Exists(Path.Join(directory, root)));

    // The sources both drives' builds start from, besides the DOS's.
    private static readonly string[] s_roots = ["Controller.asm", "GcrProm.asm"];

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

        return Assemble(Path.Join(directory, "Dos4040.asm"), DosOrigin, DosSize, ("REVISION", revision));
    }

    /// <summary>
    ///  Assembles the 2040's DOS 1.2, <c>$E000-$FFFF</c>.
    /// </summary>
    /// <param name="directory">The drives' sources' directory.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDos12(string directory) =>
        Assemble(Path.Join(directory, "Dos2040.asm"), Dos12Origin, Dos12Size, symbol: null);

    /// <summary>
    ///  Assembles the controller's ROM, <c>$FC00-$FFFF</c>: the 4040's 901466-04 or the 2040's 901466-01.
    /// </summary>
    /// <param name="directory">The drives' sources' directory.</param>
    /// <param name="model">The drive: 4040 or 2040.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The source has no such build.</exception>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleController(string directory, int model = 4040) =>
        model is 4040 or 2040
            ? Assemble(Path.Join(directory, "Controller.asm"), ControllerOrigin, ControllerSize, ("MODEL", model))
            : throw new ArgumentOutOfRangeException(
                nameof(model),
                "The controller's source builds a 4040's or a 2040's.");

    /// <summary>
    ///  Assembles the GCR PROM, 901467.
    /// </summary>
    /// <param name="directory">The drives' sources' directory.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleGcr(string directory) =>
        Assemble(Path.Join(directory, "GcrProm.asm"), origin: 0, GcrSize, symbol: null);

    /// <summary>
    ///  Builds a 4040's ROMs from the sources, byte-identical to the chips.
    /// </summary>
    /// <param name="revision">DOS 2.0's revision: 2, MAME's default, or 1.</param>
    /// <param name="directory">The drives' sources' directory, or null for the copy beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The source has no such revision.</exception>
    /// <exception cref="IOException">A source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Cbm4040Roms BuildRoms(int revision = 2, string? directory = null)
    {
        string folder = directory ?? RomDirectory;
        AssemblyResult[] built = ParallelRomBuild.InOrder(
            () => AssembleDos(folder, revision),
            () => AssembleController(folder),
            () => AssembleGcr(folder));

        return new(
            built[0].Sections[0].Bytes.Span,
            built[1].Sections[0].Bytes.Span,
            built[2].Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Builds a 2040's ROMs from the sources, byte-identical to the chips: DOS 1.2 in the DOS image's upper 8K, the
    ///  empty socket's 4K as zeros.
    /// </summary>
    /// <param name="directory">The drives' sources' directory, or null for the copy beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="IOException">A source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A source cannot be opened.</exception>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Cbm4040Roms Build2040Roms(string? directory = null)
    {
        string folder = directory ?? RomDirectory;
        AssemblyResult[] built = ParallelRomBuild.InOrder(
            () => AssembleDos12(folder),
            () => AssembleController(folder, 2040),
            () => AssembleGcr(folder));

        byte[] dos = new byte[DosSize];
        built[0].Sections[0].Bytes.Span.CopyTo(dos.AsSpan(Dos12Origin - DosOrigin));
        return new(
            dos,
            built[1].Sections[0].Bytes.Span,
            built[2].Sections[0].Bytes.Span,
            "2040");
    }

    // Assembles a root, with a symbol predefined when given.
    private static AssemblyResult Assemble(string path, int origin, int size, (string Name, int Value)? symbol)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> symbols = [];
        if (symbol is { } predefined) { symbols[predefined.Name] = predefined.Value; }
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblySource source = new(File.ReadAllText(full), full);
        AssemblyResult result = SourceBuild.AssembleForMachine(source, options, cacheImage: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
