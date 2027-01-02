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
/// <param name="Every">
///  How far apart the addresses of two of its bytes in a row are (<see cref="RomSocket.Every"/>).
/// </param>
/// <param name="Checksums">
///  The bytes that make the sums of its parts 0, in the order they are set, or null for none.
/// </param>
/// <param name="Upper">The address of its second half's first byte (<see cref="RomSocket.Upper"/>), or null.</param>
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
    IReadOnlyDictionary<string, long> Defines,
    int Every = 1,
    IReadOnlyList<RomChecksum>? Checksums = null,
    int? Upper = null)
{
    /// <summary>
    ///  The most bytes a ROM can have, and a source too: an 8-bit processor's address space, or a segment of an 8086's.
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
    ///  Gets the addresses that a chip is built from: its own, with those of the chip beside it when each has every other one.
    /// </summary>
    /// <param name="address">The address of the chip's first byte.</param>
    /// <param name="size">The chip's size.</param>
    /// <param name="every">How far apart the addresses of its bytes are, as <see cref="RomSocket.Every"/> says.</param>
    /// <param name="upper">The address of its second half's first byte, as <see cref="RomSocket.Upper"/> says.</param>
    /// <returns>The first address, and how many there are.</returns>
    internal static (int Start, int Length) Image(int address, int size, int every, int? upper = null)
    {
        if (upper is { } half) { return (address, half + (size / 2) - address); }
        int step = Math.Abs(every);
        int first = every < 0 ? address - ((size - 1) * step) : address;
        return (first / step * step, size * step);
    }

    /// <summary>
    ///  Builds the ROM from its sources as they are now.
    /// </summary>
    /// <returns>The chip's bytes, <c>$FF</c> where no source has any.</returns>
    /// <exception cref="InvalidDataException">A source has errors, or none has anything for the chip.</exception>
    /// <exception cref="IOException">A source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A source cannot be read.</exception>
    internal RomBuild Build()
    {
        // What is assembled has the chip's addresses, and those that a sum also counts, which can be in the chip beside it.
        (int chipStart, int chipLength) = Image(Address, Size, Every, Upper);
        IReadOnlyList<RomChecksum> sums = Checksums ?? [];
        int start = sums.Aggregate(chipStart, static (least, sum) => Math.Min(least, sum.From));
        byte[] image = new byte[sums.Aggregate(chipStart + chipLength, static (most, sum) => Math.Max(most, sum.From + sum.Size)) - start];
        image.AsSpan().Fill(0xFF);
        bool isFilled = false;
        RomSourceResolver resolver = new(Folder, isConfined: RomPackage.IsUnpacked(Folder));
        List<AssemblyResult> built = [];
        foreach (RomSource source in Sources)
        {
            AssemblyResult result = Assemble(source, resolver);
            built.Add(result);

            // A source with a place of its own has nothing before it, as what an .org skips would be.
            int moved = source.Place is { } place ? place - FirstAddress(result, source) : 0;
            int least = Math.Max(source.Place ?? start, start);
            foreach (AssemblySection section in result.Sections)
            {
                // A source can reach past the chip, as AppleSoft does, which is in two.
                int first = Math.Max(section.Origin + moved, least);
                int end = Math.Min(section.Origin + moved + section.Bytes.Length, start + image.Length);
                if (first >= end) { continue; }
                int from = first - section.Origin - moved;
                section.Bytes.Span.Slice(from, end - first).CopyTo(image.AsSpan(first - start));
                isFilled |= first < chipStart + chipLength && end > chipStart;
            }
        }

        if (!isFilled)
        {
            throw new InvalidDataException(
                $"Nothing in {DisplayName}'s sources is at ${chipStart:X4}-${chipStart + chipLength - 1:X4}; give a source an .org or an 'address'.");
        }

        foreach (RomChecksum sum in sums)
        {
            image[sum.Address - start] = 0;
            int total = 0;
            foreach (byte value in image.AsSpan(sum.From - start, sum.Size)) { total += value; }
            image[sum.Address - start] = (byte)-total;
        }

        byte[] chip = new byte[Size];
        for (int index = 0; index < chip.Length; index++) { chip[index] = image[AddressOf(index) - start]; }
        return new(chip, built, resolver.Files, resolver.Outside);

        // Where a source's own first byte is, past what an .org skips.
        static int FirstAddress(AssemblyResult result, RomSource source) => result.SourceMap
            .Where(entry => entry.Size != 0 && entry.Operation != ".ORG")
            .Select(entry => (int?)(result.Sections[entry.Section].Origin + entry.Offset))
            .Min() ?? throw new InvalidDataException($"{source.Path} has no bytes.");

        int AddressOf(int index) => Upper is { } upper && index >= Size / 2 ? upper + index - (Size / 2) : Address + (index * Every);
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
        Dictionary<string, long> defines = Defines.Concat(source.Defines ?? new Dictionary<string, long>())
            .GroupBy(define => define.Key)
            .ToDictionary(same => same.Key, same => same.Last().Value);

        return new((source.Cpu ?? Cpu).AssemblerName, origin, source.Size ?? (AddressSpace - (origin % AddressSpace)))
        {
            Dialect = source.Dialect ?? AssemblyDialect.Native,
            SourceResolver = resolver,
            SdkPaths = [SdkModules.SdkDirectory],
            PredefinedSymbols = defines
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
