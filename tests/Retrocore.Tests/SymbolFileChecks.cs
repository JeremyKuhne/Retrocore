// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Checks that hold for every family of machines whose ROMs have symbol files.
/// </summary>
internal static class SymbolFileChecks
{
    /// <summary>
    ///  Copies a family's ROM sources without some of them.
    /// </summary>
    /// <param name="roms">The family's folder.</param>
    /// <param name="isLeftOut">Whether a file, by its path in the folder with forward slashes, is left out.</param>
    /// <returns>The copy, which the caller deletes.</returns>
    internal static string CopyWithoutSources(string roms, Func<string, bool> isLeftOut)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-nosource-").FullName;
        foreach (string file in Directory.EnumerateFiles(roms, "*", SearchOption.AllDirectories))
        {
            string name = Path.GetRelativePath(roms, file);
            if (isLeftOut(name.Replace('\\', '/'))) { continue; }
            string copy = Path.Join(folder, name);
            Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? folder);
            File.Copy(file, copy);
        }

        return folder;
    }

    /// <summary>
    ///  Checks that a family's symbol files are what <c>--symbols</c> makes of its sources now, and that they assemble to
    ///  nothing.
    /// </summary>
    /// <param name="family">The family's name for the command.</param>
    /// <param name="symbols">Its folder of symbol files.</param>
    /// <param name="project">The folder in the repository, for the message.</param>
    internal static void FollowTheSources(string family, string symbols, string project)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-symbols-").FullName;
        try
        {
            SymbolsCommand.Run([family, folder]).Should().Be(0);
            string[] made = [.. Directory.EnumerateFiles(folder).Select(file => Path.GetFileName(file)).Order()];
            made.Should().Equal(Directory.EnumerateFiles(symbols).Select(file => Path.GetFileName(file)).Order());
            foreach (string file in made)
            {
                File.ReadAllLines(Path.Join(symbols, file)).SequenceEqual(File.ReadAllLines(Path.Join(folder, file))).Should().BeTrue(
                    $"{file} must be made again: Retrocore.Debug --symbols {family} {project}");

                SourceAnalysis analysis = SourceAnalysis.Assemble(Path.Join(symbols, file), _ => null);
                analysis.Result.Success.Should().BeTrue(file);
                analysis.Result.SourceMap.Sum(entry => entry.Size).Should().Be(0, file);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Checks that the symbol files pass the editor's lint when they are all there is of the ROMs, with links that reach
    ///  each other and the sources that are left, and that those sources' links still do.
    /// </summary>
    /// <param name="folder">The copy without sources.</param>
    /// <param name="files">How many symbol files it has.</param>
    internal static void AreClean(string folder, int files)
    {
        SourceAnalysis[] sdk = [.. SourceIncludes.Roots(folder)
            .Order(StringComparer.OrdinalIgnoreCase)
            .Select(file => SourceAnalysis.Assemble(file, _ => null))];

        sdk.Count(analysis => Path.GetFileName(Path.GetDirectoryName(analysis.Root)) == "Symbols").Should().Be(files);
        string[] problems = [.. sdk
            .SelectMany(analysis => new DocumentationResolver(
                analysis.Documentation,
                analysis.OtherModules(sdk).Select(other => other.Documentation),
                isDirective: name => DirectiveDocs.Describe(name) is not null,
                isInstruction: InstructionDocs.IsMnemonic).Lint())
            .Select(problem => $"{Path.GetRelativePath(folder, problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Distinct()];

        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems.Take(40)));
    }

    /// <summary>
    ///  Checks that the debugger shows a ROM's part in a listing, which the editor assembles to the ROM's bytes.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="area">The memory area the part is in.</param>
    /// <param name="name">The listing's file name.</param>
    /// <param name="rom">The part's bytes.</param>
    /// <param name="origin">The address of the first byte.</param>
    /// <param name="gaps">The first and last addresses of other parts in it.</param>
    /// <returns>The listing's lines.</returns>
    internal static string[] CheckListing(
        DebugInfo debug,
        Enum area,
        string name,
        ReadOnlySpan<byte> rom,
        int origin,
        params ReadOnlySpan<(int First, int Last)> gaps)
    {
        RomMemory memory = new(rom.ToArray(), origin, area);
        DebugPosition position = Enumerable.Range(origin, rom.Length)
            .Select(address => debug.Modules.Select(module => module.Position(memory, (uint)address))
                .FirstOrDefault(position => position is not null && Path.GetFileName(position.Chain[^1].Path) == name))
            .FirstOrDefault(position => position is not null) ?? throw new AssertFailedException($"{name} has no lines.");

        string listing = position.Chain[^1].Path;
        RomListing.Is(listing).Should().BeTrue();

        AssemblyResult result = SourceAnalysis.Assemble(listing, _ => null).Result;
        result.Diagnostics.Should().BeEmpty(name);
        AssemblySection section = result.Sections.First(section => section.Bytes.Length != 0);
        byte[] image = new byte[rom.Length];

        // A part that is another's at the end isn't in the assembly.
        ReadOnlySpan<byte> built = section.Bytes.Span[(origin - section.Origin)..];
        built[..Math.Min(built.Length, image.Length)].CopyTo(image);
        byte[] expected = rom.ToArray();
        foreach ((int first, int last) in gaps)
        {
            image.AsSpan(first - origin, last - first + 1).Clear();
            expected.AsSpan(first - origin, last - first + 1).Clear();
        }

        image.AsSpan().SequenceEqual(expected).Should().BeTrue(name);
        return File.ReadAllLines(listing);
    }

    /// <summary>
    ///  Puts a copy of one of the SDK's sources in the user's folder of them, at the same path.
    /// </summary>
    /// <param name="source">The SDK's source.</param>
    /// <returns>The copy.</returns>
    internal static string PutUsersSource(string source)
    {
        string path = Path.GetFullPath(Path.Join(SdkFiles.UserFolder, Path.GetRelativePath(SdkModules.SdkDirectory, source)));
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        File.Copy(source, path);
        File.SetAttributes(path, FileAttributes.Normal);
        return path;
    }
}
