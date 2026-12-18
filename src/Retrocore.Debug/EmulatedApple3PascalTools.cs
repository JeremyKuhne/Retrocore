// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Media;

namespace Retrocore.Debug;

/// <summary>
///  Apple III Pascal's Compiler, Assembler and Linker, run on an emulated Apple III: the system disk (/PASCAL1) and the
///  tools (/PASCAL2) are Apple's, and the files go on a work volume, /WORK, in .D3.
/// </summary>
/// <remarks>
///  <para>
///   Apple III Pascal 1.1's two disks hold all three; for 1.2, build its disks as its update disks say, with
///   <c>--pascal sos</c>. Code files on SOS are file type $02, and text files $03.
///  </para>
/// </remarks>
internal static partial class EmulatedApple3PascalTools
{
    private const int TextType = 0x03;
    private const int CodeType = 0x02;

    // The ProFile's volume for a compile from files: room for a Compiler's sources and code, and well within the
    // 9,728 blocks .PROFILE uses.
    private const int ProFileBlocks = 4096;

    /// <summary>
    ///  Gets whether a disk image holds a SOS volume, such as Apple III Pascal's, rather than a Pascal one.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>Whether it is SOS.</returns>
    internal static bool IsSos(string path)
    {
        try
        {
            _ = SosVolume.Read(DiskImageFile.Sectors(path), proDosOrder: false);
            return true;
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Compiles a source with Apple III Pascal's Compiler.
    /// </summary>
    /// <param name="source">The program, as plain text.</param>
    /// <param name="systemDisk">/PASCAL1's image.</param>
    /// <param name="toolsDisk">/PASCAL2's image, with <c>SYSTEM.COMPILER</c>.</param>
    /// <param name="listing">A listing file's name to write on /WORK and read back, or null for none.</param>
    /// <param name="roms">The SDK's sources, or null for the copy beside the host.</param>
    /// <param name="files">Code files to put on /WORK beside the source, by name, such as the units it USES.</param>
    /// <param name="skipToolReads">Whether to skip supported physical sector reads from /PASCAL2.</param>
    /// <returns>The code file, or null on an error; the final screen; the listing, or null; and skip count.</returns>
    /// <exception cref="TimeoutException">The system never booted, or the Compiler never finished.</exception>
    internal static (byte[]? Code, string Screen, string? Listing, int SkippedToolSectors) Compile(
        string source,
        string systemDisk,
        string toolsDisk,
        string? listing,
        string? roms = null,
        IReadOnlyDictionary<string, byte[]>? files = null,
        bool skipToolReads = false)
    {
        byte[] text = PascalTextFile.Write(source);
        IReadOnlyDictionary<string, byte[]> units = files ?? new Dictionary<string, byte[]>();

        // A source too long to leave room on /WORK for its code, such as a Compiler's, has the code go to /OUT; one too
        // long for /WORK at all is split, at most its second half included from /OUT, which leaves room there for the code.
        bool large = text.Length > 100 * 512;
        string? rest = null;
        if (Work(text, units) is not { } work)
        {
            (string first, rest) = EmulatedPascalCompiler.Split(source, "/OUT/REST.TEXT", limit: 0);
            work = Work(PascalTextFile.Write(first), units) ?? throw new InvalidOperationException("/WORK has no room for half the source.");
        }

        SosVolumeBuilder? outputVolume = large ? new("OUT") : null;
        if (rest is not null) { outputVolume?.Add("REST.TEXT", TextType, auxType: 0, PascalTextFile.Write(rest)); }
        byte[]? output = outputVolume?.Build(proDosOrder: false);
        // The source and code are named by their volumes; only the units a source's $U options name need the prefix.
        EmulatedApple3PascalSystem system = new(
            File.ReadAllBytes(systemDisk),
            File.ReadAllBytes(toolsDisk),
            work.Build(proDosOrder: false),
            roms,
            output,
            prefix: files is { Count: > 0 },
            skipToolReads: skipToolReads);

        string screen = RunCompiler(system, large ? "/OUT/HOST" : "/WORK/HOST", listing, seconds: large ? 7_200 : 1_800, out bool finished);
        if (!finished) { return (null, screen, null, system.SkippedToolSectors); }

        SosVolume volume = system.EjectWork();
        string? listed = listing is not null && Has(volume, listing) ? PascalTextFile.Read(volume.ReadFile(listing)) : null;
        SosVolume codes = large ? system.EjectOutput() : volume;
        byte[]? compiled = Has(codes, "HOST.CODE") ? codes.ReadFile("HOST.CODE") : null;
        if (compiled is not null) { EmulatedPascalCompiler.RestoreAlignment(compiled, source); }
        return (compiled, screen, listed, system.SkippedToolSectors);
    }

    /// <summary>
    ///  Compiles a source made of a main file and the files it includes with Apple III Pascal's Compiler, all of them
    ///  on a ProFile.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ProFile, in slot 4, holds /WORK: the main file, as <c>SOURCE.TEXT</c>, the text files given and the code
    ///   files it uses; the code file goes there too. The main file's <c>(*$I NAME.TEXT*)</c> and
    ///   <c>{$I NAME.TEXT}</c> directives name the included files without a volume, and each is given /WORK's, which
    ///   1.0 needs: its Filer, on its damaged first disk, cannot set the prefix. The Compiler includes no file from an
    ///   included one, so only the main file's directives are read.
    ///  </para>
    /// </remarks>
    /// <param name="main">The main file's text.</param>
    /// <param name="included">The included files' texts, by name, such as <c>PASCALCO.TEXT</c>.</param>
    /// <param name="systemDisk">/PASCAL1's image.</param>
    /// <param name="toolsDisk">/PASCAL2's image, with <c>SYSTEM.COMPILER</c>.</param>
    /// <param name="roms">The SDK's sources, or null for the copy beside the host.</param>
    /// <param name="files">Code files to put on /WORK beside the source, by name, such as the units it USES.</param>
    /// <returns>The code file, or null on an error; and the final screen.</returns>
    /// <exception cref="IOException">
    ///  A directive names a file not given, a file's name is not a SOS name, a text file and a code file share a name
    ///  or a text file is named <c>SOURCE.TEXT</c>, the main file's, or the files do not fit on /WORK.
    /// </exception>
    /// <exception cref="TimeoutException">The system never booted, or the Compiler never finished.</exception>
    internal static (byte[]? Code, string Screen) CompileFiles(
        string main,
        IReadOnlyDictionary<string, string> included,
        string systemDisk,
        string toolsDisk,
        string? roms = null,
        IReadOnlyDictionary<string, byte[]>? files = null)
    {
        Dictionary<string, string> texts = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string name, string text) in included) { texts[EmulatedPascalCompiler.Normalized(name)] = text; }

        string source = EmulatedPascalCompiler.IncludeDirective().Replace(main, match =>
        {
            if (match.Groups["name"].Value.StartsWith('/')) { return match.Value; }

            string name = EmulatedPascalCompiler.Normalized(match.Groups["name"].Value);
            return !texts.ContainsKey(name)
                ? throw new IOException($"The main file includes {match.Groups["name"].Value}, which is not given.")
                : match.Value.StartsWith('{') ? $"{{$I /WORK/{name}}}" : $"(*$I /WORK/{name}*)";
        });

        SosVolumeBuilder work = new("WORK", ProFileBlocks);
        try
        {
            work.Add("SOURCE.TEXT", TextType, auxType: 0, PascalTextFile.Write(source));
            foreach ((string name, string text) in texts)
            {
                work.Add(name, TextType, auxType: 0, PascalTextFile.Write(text));
            }

            foreach ((string name, byte[] data) in files ?? new Dictionary<string, byte[]>())
            {
                work.Add(name, CodeType, auxType: 0, data);
            }
        }
        catch (InvalidOperationException full)
        {
            throw new IOException($"The files do not fit: {full.Message}", full);
        }
        catch (ArgumentException name)
        {
            throw new IOException($"/WORK cannot hold the files as named: {name.Message}", name);
        }

        // .D3 holds an empty volume: the work is on the ProFile.
        EmulatedApple3PascalSystem system = new(
            File.ReadAllBytes(systemDisk),
            File.ReadAllBytes(toolsDisk),
            new SosVolumeBuilder("SPARE").Build(proDosOrder: false),
            roms,
            prefix: files is { Count: > 0 },
            proFile: work.Build(proDosOrder: true));

        string screen = RunCompiler(system, "/WORK/HOST", listing: null, seconds: 7_200, out bool finished);
        if (!finished) { return (null, screen); }

        SosVolume volume = system.ReadProFile();
        byte[]? code = Has(volume, "HOST.CODE") ? volume.ReadFile("HOST.CODE") : null;
        if (code is not null) { EmulatedPascalCompiler.RestoreAlignment(code, main + string.Concat(included.Values)); }
        return (code, screen);
    }

    // Runs the Compiler on /WORK/SOURCE.TEXT, to a code file, and waits for it to finish and the command line to come
    // back; finished is false when it stopped at an error. Returns the screen as the Compiler left it.
    private static string RunCompiler(EmulatedApple3PascalSystem system, string codeFile, string? listing, int seconds, out bool finished)
    {
        system.Type("C");
        Expect(system, "Compile what text?", "The Compiler never asked for its text");
        system.Type("/WORK/SOURCE\n");
        Expect(system, "To what codefile?", "The Compiler never asked for a code file");
        system.Type($"{codeFile}\n");

        // 1.0's Compiler asks for no listing, and starts on the source's first line; 1.2's shows its name before it asks.
        if (system.WaitFor(["Listing file", "<   0>"], seconds: 60) == "Listing file")
        {
            system.Type(listing is null ? "\n" : $"/WORK/{listing}\n");
        }

        // It ends with the space it had left, or stops at an error with a prompt to go on, stop or edit.
        string ended = system.WaitFor(["Smallest available space", "<esc>", "continue"], seconds)
            ?? throw new TimeoutException($"The Compiler never finished:\n{system.Screen}");

        string screen = system.Screen;
        finished = ended == "Smallest available space";
        if (!finished) { return screen; }

        Expect(system, EmulatedApple3PascalSystem.CommandLine, "The system never came back from the Compiler");
        system.Run(tenths: 20);
        return screen;
    }

    /// <summary>
    ///  Assembles a 6502 source with Apple III Pascal's Assembler.
    /// </summary>
    /// <param name="source">The source, as plain text, in the Assembler's syntax.</param>
    /// <param name="systemDisk">/PASCAL1's image.</param>
    /// <param name="toolsDisk">/PASCAL2's image, with <c>SYSTEM.ASSMBLER</c> and <c>OPCODES.6502</c>.</param>
    /// <param name="roms">The SDK's sources, or null for the copy beside the host.</param>
    /// <returns>The code file, or null when the Assembler flagged errors; and the screen when it finished.</returns>
    /// <exception cref="TimeoutException">The system never booted, or the Assembler never finished.</exception>
    internal static (byte[]? Code, string Screen) Assemble(string source, string systemDisk, string toolsDisk, string? roms = null)
    {
        SosVolumeBuilder work = new("WORK");
        work.Add("SOURCE.TEXT", TextType, auxType: 0, PascalTextFile.Write(source));
        EmulatedApple3PascalSystem system = new(File.ReadAllBytes(systemDisk), File.ReadAllBytes(toolsDisk), work.Build(proDosOrder: false), roms);

        system.Type("A");
        Expect(system, "Assemble what text?", "The Assembler never asked for its text");
        system.Type("/WORK/SOURCE\n");
        Expect(system, "To what codefile?", "The Assembler never asked for a code file");
        system.Type("/WORK/ASSEMBLED\n");
        Expect(system, "Assembler listing", "The Assembler never asked for a listing");
        system.Type("\n");

        // It ends with its count of errors, or stops at an error with a prompt to edit, go on or stop.
        string ended = system.WaitFor(["Errors flagged", "<esc>"], seconds: 1_800)
            ?? throw new TimeoutException($"The Assembler never finished:\n{system.Screen}");

        string screen = system.Screen;
        Match count = Errors().Match(screen);
        if (ended != "Errors flagged" || !count.Success || count.Groups[1].Value != "0") { return (null, screen); }

        Expect(system, EmulatedApple3PascalSystem.CommandLine, "The system never came back from the Assembler");
        system.Run(tenths: 20);
        SosVolume volume = system.EjectWork();
        return (Has(volume, "ASSEMBLED.CODE") ? volume.ReadFile("ASSEMBLED.CODE") : null, screen);
    }

    /// <summary>
    ///  Links a host code file with library code files with Apple III Pascal's Linker.
    /// </summary>
    /// <param name="host">The host code file.</param>
    /// <param name="libraries">The library code files, in the order the Linker opens them.</param>
    /// <param name="systemDisk">/PASCAL1's image.</param>
    /// <param name="toolsDisk">/PASCAL2's image, with <c>SYSTEM.LINKER</c>.</param>
    /// <param name="roms">The SDK's sources, or null for the copy beside the host.</param>
    /// <returns>The linked code file, or null when the Linker wrote none; and the screen when it finished.</returns>
    /// <exception cref="TimeoutException">The system never booted, or the Linker never finished.</exception>
    internal static (byte[]? Code, string Screen) Link(
        byte[] host,
        IReadOnlyList<byte[]> libraries,
        string systemDisk,
        string toolsDisk,
        string? roms = null)
    {
        SosVolumeBuilder work = new("WORK");
        work.Add("HOST.CODE", CodeType, auxType: 0, host);
        for (int index = 0; index < libraries.Count; index++)
        {
            work.Add($"LIB{index + 1}.CODE", CodeType, auxType: 0, libraries[index]);
        }

        // The host by name; each library by name, then an empty line; no map; and the output.
        EmulatedApple3PascalSystem system = new(File.ReadAllBytes(systemDisk), File.ReadAllBytes(toolsDisk), work.Build(proDosOrder: false), roms);
        system.Type("L");
        Expect(system, "Host file?", "The Linker never asked for a host");
        system.Type("/WORK/HOST\n");
        for (int index = 0; index <= libraries.Count; index++)
        {
            Expect(system, index == 0 ? "Lib file?" : $"Opening /WORK/LIB{index}.CODE", "The Linker never asked for a library");
            system.Run(tenths: 5);
            system.Type(index < libraries.Count ? $"/WORK/LIB{index + 1}\n" : "\n");
        }

        Expect(system, "Map file?", "The Linker never asked for a map");
        system.Type("\n");
        string? asked = system.WaitFor(["Output file?"], seconds: 120);
        if (asked is null) { return (null, system.Screen); }

        system.Type("/WORK/LINKED\n");
        Expect(system, EmulatedApple3PascalSystem.CommandLine, "The Linker never finished");
        string screen = system.Screen;
        system.Run(tenths: 20);
        SosVolume volume = system.EjectWork();
        return (Has(volume, "LINKED.CODE") ? volume.ReadFile("LINKED.CODE") : null, screen);
    }

    // /WORK with a source and code files beside it, or null when they do not fit.
    private static SosVolumeBuilder? Work(byte[] text, IReadOnlyDictionary<string, byte[]> codes)
    {
        SosVolumeBuilder work = new("WORK");
        try
        {
            work.Add("SOURCE.TEXT", TextType, auxType: 0, text);
            foreach ((string name, byte[] data) in codes) { work.Add(name, CodeType, auxType: 0, data); }
            return work;
        }
        catch (InvalidOperationException)
        {
            return null;
        }
    }

    private static bool Has(SosVolume volume, string name) =>
        volume.Files.Any(file => string.Equals(file.Name, name, StringComparison.OrdinalIgnoreCase));

    private static void Expect(EmulatedApple3PascalSystem system, string text, string failure)
    {
        if (system.WaitFor([text], seconds: 600) is null)
        {
            throw new TimeoutException($"{failure}:\n{system.Screen}");
        }
    }

    [GeneratedRegex(@"(\d+)\s+Errors flagged")]
    private static partial Regex Errors();
}
