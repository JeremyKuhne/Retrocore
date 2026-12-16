// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;
using Touki.Text;

namespace Retrocore.Debug;

/// <summary>
///  Disassembles a 6502 program into native source that assembles back to the same bytes, naming what it uses of
///  the machine by the SDK sources' names.
/// </summary>
/// <remarks>
///  <para>
///   <c>--disassemble input.bin output.asm --origin $0800</c>, or <c>--disassemble --disk image.dsk --file "NAME"
///   output.asm</c> for a binary file on a DOS disk, which gives its own address. <c>--machine</c> (<c>ii</c>,
///   <c>iiplus</c>, <c>iie</c> or <c>iie-enhanced</c>, by default <c>iiplus</c>) picks whose Monitor, firmware and
///   BASIC name addresses; <c>--dos</c> (<c>3.3</c>, <c>3.3-1980</c>, <c>3.2</c> or <c>none</c>, by default
///   <c>3.3</c>) whose DOS does, where it runs in 48K; <c>--cpu</c> the instruction set, by default <c>Mos6502</c>
///   (another CPU's program, such as a Z80's with <c>--cpu Z80</c>, gets no machine's names, as with
///   <c>--machine none</c>, and a 68000's with <c>--cpu M68000</c> may sit anywhere below $1000000);
///   <c>--hints</c> a <see cref="DisassemblyHints"/> file; and <c>--case lower</c> writes a 6502 family program's
///   mnemonics and registers in lowercase, as the SDK's sources are, rather than in capitals.
///  </para>
///  <para>
///   Code is found by following it from the program's first byte and the hints' entry points; bytes it never
///   reaches stay <c>.byte</c>. The command assembles what it wrote and says whether the bytes match, then lists the
///   ranges it left as bytes, which are where hints help.
///  </para>
/// </remarks>
internal static partial class DisassembleCommand
{
    private const string Usage = """
        Usage: --disassemble input.bin output.asm --origin $0800
               --disassemble --disk image.dsk --file "NAME" output.asm
        Options: --machine ii|iiplus|iie|iie-enhanced|none  --dos 3.3|3.3-1980|3.2|none  --cpu Mos6502|Z80|...
                 --hints hints.json  --case upper|lower
                 --sdk-roms directory (the SDK's ROM sources, by default those beside this host)
        """;

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>--disassemble</c>.</param>
    /// <returns>The process exit code: 0 when the source assembles to the same bytes.</returns>
    internal static int Run(string[] args)
    {
        List<string> positional = [];

        Dictionary<string, string> options = [with(StringComparer.OrdinalIgnoreCase)];
        for (int index = 0; index < args.Length; index++)
        {
            if (!args[index].StartsWith("--", StringComparison.Ordinal))
            {
                positional.Add(args[index]);
            }
            else if (index + 1 < args.Length)
            {
                options[args[index]] = args[++index];
            }
            else
            {
                return Fail($"{args[index]} needs a value.\n{Usage}", code: 2);
            }
        }

        bool fromDisk = options.ContainsKey("--disk");
        if (positional.Count != (fromDisk ? 1 : 2) || (fromDisk && !options.ContainsKey("--file")))
        {
            return Fail(Usage, code: 2);
        }

        try
        {
            (byte[] image, int origin, string what) = fromDisk
                ? FromDisk(options["--disk"], options["--file"])
                : FromFile(positional[0], options);

            string cpu = options.GetValueOrDefault("--cpu") ?? "Mos6502";
            if (!CpuCatalog.InstructionSets.ContainsKey(cpu))
            {
                throw new ArgumentException($"--cpu must be one of {string.Join(", ", CpuCatalog.InstructionSets.Keys)}.");
            }

            // Only the Apple II's sources name addresses, for the 6502 family; another CPU's program gets no machine's
            // names, so asking for an Apple II with it is a mistake.
            bool apple = CpuCatalog.Get(cpu).Description == CpuCatalog.Get("Mos6502").Description;
            string machineName = options.GetValueOrDefault("--machine") ?? (apple ? "iiplus" : "none");
            if (!apple && machineName != "none")
            {
                throw new ArgumentException($"--machine {machineName} is an Apple II, whose names are for 6502 code; use --machine none with --cpu {cpu}.");
            }

            Apple2Model? model = Model(machineName);
            string dos = model is null ? "none" : options.GetValueOrDefault("--dos") ?? "3.3";
            DisassemblyHints hints = options.TryGetValue("--hints", out string? path) ? DisassemblyHints.Read(path) : new();
            bool lowercase = options.GetValueOrDefault("--case") switch
            {
                null or "upper" => false,
                "lower" => apple ? true : throw new ArgumentException("--case lower is for the 6502 family's programs."),
                string other => throw new ArgumentException($"--case must be upper or lower, not {other}.")
            };

            DisassemblyProgram program = new(image, origin, what, cpu, hints);
            string? roms = options.GetValueOrDefault("--sdk-roms");
            Dictionary<ushort, (string Name, string File)> machine = model is { } named ? MachineSymbols.For(named, dos, roms) : [];
            return Disassemble(program, positional[^1], model, dos, machine, lowercase);
        }
        catch (Exception exception) when (Expected(exception))
        {
            return Fail(exception.Message);
        }
    }

    private static bool Expected(Exception exception) => exception is InvalidDataException
        or IOException
        or ArgumentException
        or JsonException
        or FormatException
        or OverflowException
        or InvalidOperationException;

    private static int Disassemble(
        DisassemblyProgram program,
        string output,
        Apple2Model? model,
        string dos,
        Dictionary<ushort, (string Name, string File)> machine,
        bool lowercase)
    {
        // The first pass finds what the code refers to; only those of the machine's names go in the source.
        DisassemblyResult found = Disassembler.Analyze(program.Project(new Dictionary<uint, string>()));
        Dictionary<uint, string> names = [];

        Dictionary<string, string> files = [with(StringComparer.Ordinal)];
        HashSet<string> hinted = new(program.Hints.Names.Values, StringComparer.Ordinal);

        // The analysis takes only plain names, so a name in a scope, such as LowRes::Plot, goes in as a stand-in
        // that the written source turns back into the qualified name.
        ScopedNames scoped = new(hinted.Concat(machine.Values.Select(symbol => symbol.Name)));
        foreach (uint target in found.References.Select(reference => reference.Target).Distinct())
        {
            if (program.Contains(target) || program.Hints.Names.ContainsKey(target)) { continue; }

            // Only the Apple II's sources name addresses, all of them 16-bit.
            if (target > ushort.MaxValue
                || !machine.TryGetValue((ushort)target, out var symbol)
                || hinted.Contains(symbol.Name))
            {
                continue;
            }

            string name = ScopedNames.IsScoped(symbol.Name) ? scoped.StandInFor(symbol.Name) : symbol.Name;

            names[target] = name;
            files[name] = symbol.File;
        }

        // A name the analysis refuses as a symbol, one that is not a plain identifier or is another's, is left out.
        DisassemblyResult result = Disassembler.Analyze(program.Project(names));
        uint[] refused = Refused(result, names);
        while (refused.Length > 0)
        {
            foreach (uint address in refused) { names.Remove(address); }
            result = Disassembler.Analyze(program.Project(names));
            refused = Refused(result, names);
        }

        if (!result.Success)
        {
            string Describe(DisassemblyDiagnostic diagnostic) =>
                $"{Hex(program, diagnostic.Address)}: {diagnostic.Code} {diagnostic.Message}";

            return Fail(string.Join('\n', result.Diagnostics.Where(diagnostic => diagnostic.IsError).Select(Describe)));
        }

        string at = Hex(program, (uint)program.Origin);
        string heading = $"{program.What}: {program.Image.Length} bytes (${program.Image.Length:X4}) at {at}."
            + (model is not { } named
                ? ""
                : $"\nNames outside the program are the SDK sources' for the {named.DisplayName()}"
                    + (dos == "none" ? "." : $" and DOS {dos}."));

        string source = Arrange(result.ExportSource(), heading, files, hinted, scoped);
        if (lowercase) { source = Lowercase(source); }
        File.WriteAllText(output, source);
        string? difference = Difference(source, output, program);
        Report(program, result, output, names.Count, difference);
        return difference is null ? 0 : 1;
    }

    /// <summary>
    ///  Writes a 6502 family source's instructions in lowercase: each mnemonic, the index registers after a comma, and
    ///  the accumulator as an operand. Names and numbers keep their case.
    /// </summary>
    /// <param name="source">The source, its instructions in capitals.</param>
    /// <returns>The source with its instructions in lowercase.</returns>
    internal static string Lowercase(string source) => Instruction().Replace(source, match =>
    {
        string operand = IndexRegister().Replace(match.Groups["operand"].Value, index => index.Value.ToLowerInvariant());
        if (operand.Trim() == "A") { operand = operand.Replace('A', 'a'); }
        return match.Groups["indent"].Value + match.Groups["mnemonic"].Value.ToLowerInvariant() + operand + match.Groups["comment"].Value;
    });

    // An instruction line: its indentation, a mnemonic in capitals (BBR3 and the like with a bit number), its operand
    // and its comment.
    [GeneratedRegex(@"^(?<indent>[ \t]+)(?<mnemonic>[A-Z]{3}[0-7]?)(?<operand>(?:[ \t][^;\n]*)?)(?<comment>;[^\n]*)?$", RegexOptions.Multiline)]
    private static partial Regex Instruction();

    // An index register after the comma that ends an operand.
    [GeneratedRegex(@",[XYS](?=\s*$)")]
    private static partial Regex IndexRegister();

    // An address as the program's CPU writes it: four hex digits for a 16-bit CPU, six for the 68000.
    private static string Hex(DisassemblyProgram program, uint address) =>
        "$" + address.ToString($"X{program.Set.Description.AddressDigits}", CultureInfo.InvariantCulture);

    private static uint[] Refused(DisassemblyResult result, Dictionary<uint, string> names) =>
        [.. result.Diagnostics
            .Where(diagnostic => diagnostic.Code == "RCDIS002")
            .Select(diagnostic => diagnostic.Address)
            .Where(names.ContainsKey)];

    /// <summary>
    ///  Arranges the exported source under a heading, its equates grouped by the file that names them. A scoped
    ///  name's stand-in becomes its qualified name in the code, and its equate is defined inside its scopes, each
    ///  scope opened once in a group and continued in a later one.
    /// </summary>
    /// <param name="exported">The analysis's exported source.</param>
    /// <param name="heading">The heading's lines.</param>
    /// <param name="files">For each machine name or stand-in, the file that names it.</param>
    /// <param name="hinted">The hints' names.</param>
    /// <param name="scoped">The stand-ins and the qualified names they stand for.</param>
    /// <returns>The source to write.</returns>
    internal static string Arrange(
        string exported,
        string heading,
        Dictionary<string, string> files,
        HashSet<string> hinted,
        ScopedNames scoped)
    {
        string[] lines = exported.Split('\n');
        int code = Array.FindIndex(lines, line => line.StartsWith(".org ", StringComparison.Ordinal));
        List<(string Name, string Value, string? Group)> equates = [];
        foreach (string line in lines[1..code])
        {
            int equals = line.IndexOf(" = ", StringComparison.Ordinal);
            string name = line[..equals];
            string? group = files.TryGetValue(name, out string? file) ? file : hinted.Contains(name) ? "" : null;
            equates.Add((name, line[(equals + 3)..], group));
        }

        HashSet<string> opened = [with(StringComparer.Ordinal)];
        using ValueStringBuilder source = new(exported.Length + 1024, CultureInfo.InvariantCulture);
        foreach (string line in heading.Split('\n')) { source.Append($"; {line}\n"); }
        source.Append($"\n{lines[0]}\n");
        foreach (IGrouping<string?, (string Name, string Value, string? Group)> group in equates
            .GroupBy(equate => equate.Group)
            .OrderBy(group => group.Key switch { null => 2, "" => 1, _ => 0 })
            .ThenBy(group => group.Key, StringComparer.Ordinal))
        {
            source.Append(group.Key switch
            {
                null => "\n; Not named by the sources.\n",
                "" => "\n; Named by the hints.\n",
                string file => $"\n; From {file}.\n"
            });

            foreach ((string name, string value, _) in group
                .Where(equate => !scoped.TryGetQualified(equate.Name, out _))
                .OrderBy(equate => equate.Value, StringComparer.Ordinal))
            {
                source.Append($"{name} = {value}\n");
            }

            source.Append(scoped.ScopedEquates(
                group.Where(equate => scoped.TryGetQualified(equate.Name, out _)).Select(equate => (equate.Name, equate.Value)),
                opened));
        }

        source.Append('\n');
        for (int index = code; index < lines.Length; index++)
        {
            source.Append(scoped.Qualify(lines[index]));
            if (index + 1 < lines.Length) { source.Append('\n'); }
        }

        return source.ToString();
    }

    // Where the written source assembles differently from the program, or null when it assembles the same.
    private static string? Difference(string source, string path, DisassemblyProgram program)
    {
        AssemblyOptions options = new(program.Cpu, program.Origin, program.Image.Length)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult assembled = new Assembler.Assembler().Assemble(new AssemblySource(source, Path.GetFullPath(path)), options);
        if (!assembled.Success)
        {
            return string.Join('\n', assembled.Diagnostics.Select(diagnostic => diagnostic.Message));
        }

        ReadOnlySpan<byte> bytes = assembled.Sections[0].Bytes.Span;
        int same = bytes.CommonPrefixLength(program.Image);
        return same == program.Image.Length && bytes.Length == program.Image.Length
            ? null
            : $"the first difference is at {Hex(program, (uint)(program.Origin + same))}";
    }

    private static void Report(
        DisassemblyProgram program,
        DisassemblyResult result,
        string output,
        int machineNames,
        string? difference)
    {
        int instructions = result.Instructions.Count;
        int codeBytes = result.Instructions.Sum(instruction => instruction.Size);
        Console.WriteLine($"Wrote {output}: {instructions} instructions ({codeBytes} bytes), "
            + $"{result.Image.Length - codeBytes} bytes as data, {machineNames} names from the SDK sources.");

        Console.WriteLine(difference is null
            ? "It assembles to the same bytes."
            : $"It does not assemble to the same bytes: {difference}.");

        // The ranges no code reached: data, or code that only an entry point or a jump table would show.
        AnalysisRegion[] left = [.. result.Regions.Where(region => region.Kind != AnalysisRegionKind.Code)];
        if (left.Length > 0) { Console.WriteLine("Bytes left as .byte:"); }
        foreach (AnalysisRegion region in left)
        {
            string kind = region.Kind == AnalysisRegionKind.Data ? "data by hint" : "not reached";
            uint last = region.Address + (uint)region.Length - 1;
            Console.WriteLine($"  {Hex(program, region.Address)}-{Hex(program, last)} ({region.Length} bytes, {kind})");
        }

        foreach (DisassemblyDiagnostic diagnostic in result.Diagnostics.Where(diagnostic => !diagnostic.IsError))
        {
            Console.WriteLine($"  {Hex(program, diagnostic.Address)}: {diagnostic.Message}");
        }
    }

    private static (byte[] Image, int Origin, string What) FromDisk(string disk, string name)
    {
        DosFile file = DosCommand.Find(disk, name);
        if (!file.TryGetBinary(out int address, out ReadOnlyMemory<byte> data))
        {
            throw new InvalidDataException($"\"{file.Name}\" is not a binary file; --dos extract writes its contents.");
        }

        return (data.ToArray(), address, $"\"{file.Name}\" on {Path.GetFileName(disk)}");
    }

    private static (byte[] Image, int Origin, string What) FromFile(string path, Dictionary<string, string> options)
    {
        if (!options.TryGetValue("--origin", out string? origin))
        {
            throw new ArgumentException("--origin is required for a file.");
        }

        return (File.ReadAllBytes(path), CommandAddress.Parse(origin), Path.GetFileName(path));
    }

    private static Apple2Model? Model(string name) => name switch
    {
        "none" => null,
        "ii" => Apple2Model.II,
        "iiplus" => Apple2Model.IIPlus,
        "iie" or "original" => Apple2Model.IIe,
        "iie-enhanced" or "enhanced" => Apple2Model.IIeEnhanced,
        _ => throw new ArgumentException("--machine must be ii, iiplus, iie, iie-enhanced or none.")
    };

    private static int Fail(string message, int code = 1)
    {
        Console.Error.WriteLine(message);
        return code;
    }
}
