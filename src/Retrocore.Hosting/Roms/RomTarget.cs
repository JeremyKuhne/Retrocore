// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Project;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A ROM an SDK folder builds: a target of its <c>retrocore.json</c> whose <c>kind</c> is <c>rom</c>.
/// </summary>
/// <param name="Folder">The folder's full path.</param>
/// <param name="Project">The project's name.</param>
/// <param name="Name">The target's name.</param>
/// <param name="Title">What the ROM is.</param>
/// <param name="Description">More about it, or null.</param>
/// <param name="Fits">The sockets it is for, each a board's id, a slash and a socket's id.</param>
/// <param name="Cpu">The processor its sources start in.</param>
/// <param name="Address">The address of the chip's first byte.</param>
/// <param name="Size">The chip's size, in bytes.</param>
/// <param name="Sha256">The SHA-256 of what it builds, or null while it is being worked on.</param>
/// <param name="Version">The version it was last published as, or null before the first.</param>
/// <param name="Sources">Its sources.</param>
/// <param name="Defines">The symbols its sources are given.</param>
internal sealed record RomTarget(
    string Folder,
    string Project,
    string Name,
    string Title,
    string? Description,
    IReadOnlyList<string> Fits,
    ProjectCpu Cpu,
    int Address,
    int Size,
    string? Sha256,
    string? Version,
    IReadOnlyList<RomSource> Sources,
    IReadOnlyDictionary<string, long> Defines)
{
    /// <summary>
    ///  The most bytes a ROM can have: the processor's address space.
    /// </summary>
    internal const int AddressSpace = 0x10000;

    /// <summary>
    ///  Gets what a machine's configuration calls it, such as <c>my-iie-fixes/firmware</c>.
    /// </summary>
    internal string Id => $"{Project}/{Name}";

    /// <summary>
    ///  Gets its name as it is shown, such as <c>my-iie-fixes, firmware</c>.
    /// </summary>
    internal string DisplayName => $"{Project}, {Name}";

    /// <summary>
    ///  Gets the key it says it builds, or null while it is being worked on.
    /// </summary>
    internal RomKey? Key => Sha256 is { } hash ? new(Size, hash) : null;

    /// <summary>
    ///  Builds the ROM from its sources as they are now.
    /// </summary>
    /// <returns>The chip's bytes, <c>$FF</c> where no source has any.</returns>
    /// <exception cref="InvalidDataException">A source has errors, or none has anything for the chip.</exception>
    /// <exception cref="IOException">A source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A source cannot be read.</exception>
    internal RomBuild Build()
    {
        byte[] chip = new byte[Size];
        chip.AsSpan().Fill(0xFF);
        bool isFilled = false;
        RomSourceResolver resolver = new(Folder, isConfined: RomPackage.IsUnpacked(Folder));
        List<AssemblyResult> built = [];
        foreach (RomSource source in Sources)
        {
            AssemblyResult result = Assemble(source, resolver);
            built.Add(result);
            foreach (AssemblySection section in result.Sections)
            {
                // A source can reach past the chip, as AppleSoft does, which is in two.
                int start = Math.Max(section.Origin, Address);
                int end = Math.Min(section.Origin + section.Bytes.Length, Address + Size);
                if (start >= end) { continue; }
                section.Bytes.Span[(start - section.Origin)..(end - section.Origin)].CopyTo(chip.AsSpan(start - Address));
                isFilled = true;
            }
        }

        return isFilled
            ? new(chip, built, resolver.Files, resolver.Outside)
            : throw new InvalidDataException(
                $"Nothing in {DisplayName}'s sources is at ${Address:X4}-${Address + Size - 1:X4}; give a source an .org or an 'address'.");
    }

    /// <summary>
    ///  Gets how one of its sources is assembled.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="resolver">What reads the files it includes.</param>
    /// <returns>The options.</returns>
    internal AssemblyOptions Options(RomSource source, IAssemblySourceResolver resolver)
    {
        int origin = source.Address ?? 0;
        return new(Cpu.AssemblerName, origin, AddressSpace - origin)
        {
            Dialect = source.Dialect ?? AssemblyDialect.Native,
            SourceResolver = resolver,
            SdkPaths = [SdkModules.SdkDirectory],
            PredefinedSymbols = Defines
        };
    }

    private AssemblyResult Assemble(RomSource source, RomSourceResolver resolver)
    {
        AssemblySource input = resolver.Open(source.Path);
        AssemblyResult result = SourceBuild.AssembleForMachine(input, Options(source, resolver));
        if (result.Success) { return result; }
        AssemblyDiagnostic first = result.Diagnostics[0];
        string where = first.Location is { } location ? $"{Path.GetFileName(location.Path)}({location.Line + 1})" : source.Path;
        throw new InvalidDataException($"{where}: {first.Message}");
    }
}
