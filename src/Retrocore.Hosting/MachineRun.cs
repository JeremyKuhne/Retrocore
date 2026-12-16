// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What a machine file's machine runs when it starts, as a Start Machine setup has it: a source file, a program,
///  BASIC, a disk, a tape, an executable, a cartridge, or a source on a fresh DOS disk.
/// </summary>
/// <remarks>
///  <para>
///   The kinds are the extension's run kinds (<c>extension/src/startFlow.ts</c>), and <see cref="Apply"/> makes the
///   launch options its <c>setupConfiguration</c> makes for them; a test keeps the two the same. A machine that runs
///   nothing has no run.
///  </para>
/// </remarks>
/// <param name="Kind">
///  <c>source</c>, <c>program</c>, <c>basic</c>, <c>disk</c>, <c>tape</c>, <c>executable</c>, <c>cartridge</c> or
///  <c>dosSource</c>.
/// </param>
/// <param name="Path">The file it runs.</param>
/// <param name="BasicDisk">For <c>basic</c>, the disk the machine's BASIC boots from, when it is not in ROM.</param>
/// <param name="Dos">For <c>dosSource</c>, <c>3.2</c> for a 13-sector DOS 3.2 disk; DOS 3.3 otherwise.</param>
internal sealed record MachineRun(string Kind, string? Path, string? BasicDisk = null, string? Dos = null)
{
    // The kinds a run can be; the bare machine is no run.
    private static readonly string[] s_kinds = ["source", "program", "basic", "disk", "tape", "executable", "cartridge", "dosSource"];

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
        MachineRun read = new(kind, Text(run, "path"), Text(run, "basicDisk"), Text(run, "dos"));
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
        if (Dos is not null) { run["dos"] = Dos; }
        return run;
    }

    /// <summary>
    ///  Adds the run to a machine's launch options, as the extension's Start Machine does: a source, a program or BASIC
    ///  stops on entry; an Apple II's disk is its <c>diskImage</c> and any other machine's the first of its
    ///  <c>disks</c>, which a BBC Micro <c>boot</c>s; a tape goes in the machine's tape option; a VIC-20's or 64's
    ///  cartridge goes in the expansion port beside BASIC, a ColecoVision's or Adam's in its slot, and any other's takes
    ///  BASIC's slot; a source on a DOS disk
    ///  runs without stopping.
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
                break;
            case "disk" when machine.Machine == "apple2":
                launch["diskImage"] = Path;
                break;
            case "disk":
                launch["disks"] = new JsonArray(Path);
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
                if (machine.Machine is not ("vic20" or "c64" or "colecovision" or "adam"))
                {
                    launch["basicCartridge"] = "none";
                }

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
