// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What a machine file's machine runs when it starts, as a Start Machine setup has it: a source file, a program,
///  BASIC, FORTH, a disk, a tape, an executable, a cartridge, or a source on a fresh DOS disk.
/// </summary>
/// <remarks>
///  <para>
///   The kinds are the extension's run kinds (<c>extension/src/startFlow.ts</c>), and <see cref="Apply"/> makes the
///   launch options its <c>setupConfiguration</c> makes for them; a test keeps the two the same. A machine that runs
///   nothing has no run.
///  </para>
/// </remarks>
/// <param name="Kind">
///  <c>source</c>, <c>program</c>, <c>basic</c>, <c>forth</c>, <c>disk</c>, <c>tape</c>, <c>executable</c>,
///  <c>cartridge</c> or <c>dosSource</c>.
/// </param>
/// <param name="Path">The file it runs.</param>
/// <param name="BasicDisk">For <c>basic</c>, the disk the machine's BASIC boots from, when it is not in ROM.</param>
/// <param name="BasicTape">
///  For <c>basic</c>, the tape the machine's BASIC loads from, when it is on one, as the Adam's SmartBASIC is; it goes
///  in the machine's tape option.
/// </param>
/// <param name="BasicModule">
///  For <c>basic</c>, the cartridge the program's BASIC is in, when it is on one, as TI Extended BASIC is.
/// </param>
/// <param name="BasicImage">
///  For <c>basic</c>, the memory image the machine's BASIC is, when it is a program loaded at <c>$0000</c>, as the
///  Altair's is.
/// </param>
/// <param name="Dos">For <c>dosSource</c>, <c>3.2</c> for a 13-sector DOS 3.2 disk; DOS 3.3 otherwise.</param>
internal sealed record MachineRun(
    string Kind,
    string? Path,
    string? BasicDisk = null,
    string? Dos = null,
    string? BasicTape = null,
    string? BasicModule = null,
    string? BasicImage = null)
{
    // The kinds a run can be; the bare machine is no run.
    private static readonly string[] s_kinds = ["source", "program", "basic", "forth", "disk", "tape", "executable", "cartridge", "dosSource"];

    /// <summary>
    ///  Reads a run as a machine file has it.
    /// </summary>
    /// <param name="run">The run's object.</param>
    /// <param name="strict">
    ///  Whether it must be a run this version knows: false for a file of a newer format, whose run may be of a kind
    ///  this version does not know, so the file is still read; <see cref="Apply"/> then refuses it.
    /// </param>
    /// <returns>The run.</returns>
    /// <exception cref="InvalidDataException">It is not a run this version knows.</exception>
    internal static MachineRun Read(JsonObject run, bool strict = true)
    {
        string kind = Text(run, "kind") ?? throw new InvalidDataException("run has no kind.");
        MachineRun read = new(
            kind,
            Text(run, "path"),
            Text(run, "basicDisk"),
            Text(run, "dos"),
            Text(run, "basicTape"),
            Text(run, "basicModule"),
            Text(run, "basicImage"));

        if (strict && Refusal(read) is { } refusal)
        {
            throw new InvalidDataException(refusal);
        }

        return read;
    }

    /// <summary>
    ///  Gets the run as a machine file has it, leaving out what it does not have.
    /// </summary>
    /// <returns>The run's object.</returns>
    internal JsonObject ToJson()
    {
        JsonObject run = new() { ["kind"] = Kind };
        if (Path is not null) { run["path"] = Path; }
        if (BasicDisk is not null) { run["basicDisk"] = BasicDisk; }
        if (BasicTape is not null) { run["basicTape"] = BasicTape; }
        if (BasicModule is not null) { run["basicModule"] = BasicModule; }
        if (BasicImage is not null) { run["basicImage"] = BasicImage; }
        if (Dos is not null) { run["dos"] = Dos; }
        return run;
    }

    /// <summary>
    ///  Adds the run to a machine's launch options, as the extension's Start Machine does: a source, a program or BASIC
    ///  stops on entry; a disk goes in the machine's <see cref="CatalogMachine.DiskOption"/>, a BBC Micro
    ///  <c>boot</c>ing it; a tape goes in the machine's tape option; only an Atari cartridge takes BASIC's slot;
    ///  a source on a DOS disk runs without stopping.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="launch">The launch options, changed in place.</param>
    /// <exception cref="InvalidDataException">It is not a run this version knows.</exception>
    internal void Apply(CatalogMachine machine, JsonObject launch)
    {
        if (Refusal(this) is { } refusal)
        {
            throw new InvalidDataException(refusal);
        }

        switch (Kind)
        {
            case "source":
                launch["source"] = Path;
                launch["stopOnEntry"] = true;
                break;
            case "program":
                launch["program"] = Path;
                launch["stopOnEntry"] = true;
                break;
            case "basic":
                launch["basic"] = Path;
                launch["stopOnEntry"] = true;
                if (BasicDisk is not null) { launch["disks"] = new JsonArray(BasicDisk); }
                if (BasicTape is not null) { launch[machine.TapeOption] = BasicTape; }
                if (BasicModule is not null) { launch["cartridge"] = BasicModule; }
                if (BasicImage is not null) { launch["program"] = BasicImage; }
                break;
            case "forth":
                launch["forth"] = Path;
                break;
            case "disk":
                if (machine.DiskOption is "disks" or "microdrives")
                {
                    launch[machine.DiskOption] = new JsonArray(Path);
                }
                else
                {
                    launch[machine.DiskOption] = Path;
                }

                if (machine.Machine == "bbc") { launch["boot"] = true; }
                break;
            case "tape":
                launch[machine.TapeOption] = Path;
                break;
            case "executable":
                launch["executable"] = Path;

                break;
            case "cartridge":
                launch["cartridge"] = Path;
                if (machine.Machine == "atari800") { launch["basicCartridge"] = "none"; }
                break;
            case "dosSource":
                launch["source"] = Path;
                launch["dos"] = Dos ?? "3.3";
                launch["stopOnEntry"] = false;
                break;
        }
    }

    // Why a run is not one this version knows, or null when it is.
    private static string? Refusal(MachineRun run)
    {
        if (!s_kinds.Contains(run.Kind))
        {
            return $"run's kind '{run.Kind}' is not one of {string.Join(", ", s_kinds)}.";
        }

        if (run.Dos is not (null or "3.2"))
        {
            return "run's dos must be \"3.2\" or left out.";
        }

        return run.Path is null ? $"A {run.Kind} run has no path." : null;
    }

    // A key's text, or null when it has none.
    private static string? Text(JsonObject run, string name) => run[name] switch
    {
        null => null,
        JsonValue value when value.TryGetValue(out string? text) => text,
        _ => throw new InvalidDataException($"run's {name} must be text."),
    };
}
