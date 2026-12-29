// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Msx;
using Retrocore.Media;
using Retrocore.Media.Atari;
using Retrocore.Media.Sinclair;
using Retrocore.Media.Trs80;

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  What to type on a machine that waits at its prompt to load what it starts with, as its manual has a person do it.
/// </summary>
/// <param name="Command">The command that loads it, to tell the person.</param>
/// <param name="Steps">What to type, in order.</param>
/// <remarks>
///  <para>
///   The commands are those the documents under <c>docs</c> give for each machine: C64.md, Coco.md, Dragon.md,
///   Trs80ModelI.md, Trs80Model3And2.md, Trs80Model100.md, BbcMicro.md, Atari800.md, Msx.md,
///   IbmPc.md and AmstradCpc.md. Where a machine loads each kind of program with its own command, the first file on the tape tells which
///   one it needs, and a tape whose contents don't tell has none, so that nothing wrong is typed.
///  </para>
/// </remarks>
internal sealed record LoadScript(string Command, IReadOnlyList<StartupStep> Steps) : StartupScript(Steps)
{
    private const string BasicType = "BASIC";
    private const string MachineType = "machine";

    /// <summary>
    ///  Gets what to type for what a launch starts with.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <returns>
    ///  The steps and the image they are for, which a drive can have another in the place of by now; or null when it starts by
    ///  itself, or what it starts with can't be told or read.
    /// </returns>
    internal static (LoadScript Script, string Path)? Of(JsonObject configuration)
    {
        try
        {
            if (MachineCatalog.Find(configuration) is not { } machine) { return null; }
            JsonObject setup = LaunchSetup.Of(configuration);

            // With several disks, it starts with the first drive's.
            (string? of, string? path) = setup["run"] is JsonObject run
                ? (run.String("kind"), run.String("path"))
                : (nameof(StartKind.Disk), (setup["options"]?[MachineCatalog.Media(machine).DiskOption] as JsonArray)?.FirstOrDefault() is JsonValue first
                    && first.TryGetValue(out string? disk) ? disk : null);

            return path is not null && Enum.TryParse(of, ignoreCase: true, out StartKind kind) && For(machine, kind, path) is { } script
                ? (script, path)
                : null;
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or IOException or UnauthorizedAccessException)
        {
            // The machine still starts, and what to type is the person's to know.
            return null;
        }
    }

    /// <summary>
    ///  Gets what to type for what a machine starts with.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="kind">What it starts with.</param>
    /// <param name="path">The file.</param>
    /// <returns>The steps, or null when it starts by itself or the file doesn't tell what it needs.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static LoadScript? For(CatalogMachine machine, StartKind kind, string path) =>
        (machine.Configuration["machine"], kind) switch
        {
            // The first program on the disk in device 8, at its own address; a PET's LOAD always uses the file's.
            ("c64" or "c128" or "vic20", StartKind.Disk) => Commodore("LOAD\"*\",8,1"),
            ("pet", StartKind.Disk) => Commodore("LOAD\"*\",8"),
            ("c64" or "c128" or "vic20" or "pet", StartKind.Tape) => Commodore("LOAD"),
            ("coco" or "dragon", StartKind.Tape) => ColorTape(StartFile.Files(path).FirstOrDefault()),
            ("coco", StartKind.Disk) => ColorDisk(StartFile.Files(path)),
            ("trs80-model1" or "trs80-model3", StartKind.Tape) => Trs80Tape(machine, path),
            ("trs80-model100", StartKind.Tape) => Model100Tape(path),
            ("msx", StartKind.Tape) => MsxTape(path),

            // The menu's first line, which ENTER chooses, loads a tape. The copyright line is the menu's last.
            ("spectrum", StartKind.Tape) when machine.Id == "spectrum128" =>
                new("Tape Loader", [new("\u00A9 1986 Sinclair Research Ltd", "\n")]),
            ("spectrum", StartKind.Tape) when machine.Id == "spectrumplus2" =>
                new("Tape Loader", [new("Electronics plc", "\n")]),

            // The Loader starts the disk in drive A, or without one loads a tape.
            ("spectrum", StartKind.Disk or StartKind.Tape) when machine.Id is "spectrumplus2a" or "spectrumplus3" =>
                new("Loader", [new("Drive M: available.|Drives A:, B: and M: available.", "\n")]),

            // J is LOAD at the K cursor, which the first key brings in place of the copyright line; the program starts
            // itself, or stays for RUN.
            ("spectrum", StartKind.Tape) => new("LOAD \"\"", [new("\u00A9 1982 Sinclair Research Ltd", "j\"\"\n")]),

            // The first RUN after the power comes on loads and runs the program named run from Microdrive 1.
            ("spectrum", StartKind.Disk) when machine.Id is "spectrum" or "spectrum16" => Microdrive(path),

            // One key is LOAD at the K cursor. The ZX80's programs have no names.
            ("zx81", StartKind.Tape) => machine.Id == "zx80"
                ? new("LOAD", [new("K", "w\n")])
                : new("LOAD \"\"", [new("K", "j\"\"\n")]),

            ("jupiterace", StartKind.Tape) => AceTape(path),
            ("cpc", StartKind.Disk) => CpcDisk(path),

            // Any key starts the tape once it is asked for. A computer with disk drives loads from them until |TAPE.
            ("cpc", StartKind.Tape) => CpcTape(hasDisks: machine.Id != "cpc464"),

            // Cassette BASIC, which a PC without a disk starts, looks for the first program, whatever its name, and has
            // what the function keys type on the last line.
            ("ibmpc" or "pcjr", StartKind.Tape) => new("LOAD\"CAS1:\",R", [new("Ok", "LOAD\"CAS1:\",R\n")])
            {
                Footer = "1LIST"
            },
            ("bbc", StartKind.Tape) => new("CHAIN\"\"", [new(">", "CHAIN\"\"\n")]),
            ("atari800", StartKind.Tape) when AtariTapeKind(path) == false =>
                // The OS beeps for the recorder's PLAY to be pressed, and waits for RETURN.
                new("CLOAD", [new("READY", "CLOAD\n"), new("CLOAD", "\n"), new("READY", "RUN\n")]),
            _ => null,
        };

    private static LoadScript? Microdrive(string path) => MicrodriveCartridge.FileNames(File.ReadAllBytes(path)).Contains("run")
        ? new("RUN", [new("\u00A9 1982 Sinclair Research Ltd", "r\n")])
        : null;

    /// <summary>
    ///  Gets whether an Atari's tape is one it boots from, as it does when START is held as the power comes on.
    /// </summary>
    /// <param name="path">The tape.</param>
    /// <returns>Whether it is, or null when it is neither that nor what <c>CSAVE</c> writes.</returns>
    /// <remarks>
    ///  <para>
    ///   A boot tape's first record has the number of records after its flags (<see cref="AtariTapeBuilder"/>), where
    ///   <c>CSAVE</c>'s has the high byte of a zero. What <c>LIST</c> writes is text, which starts with a line's number.
    ///  </para>
    /// </remarks>
    internal static bool? AtariTapeKind(string path)
    {
        const int Header = 3;
        if (StartFile.Extension(path) != "cas") { return null; }
        try
        {
            AtariTapeBlock? record = AtariTape.Load(File.ReadAllBytes(path)).Blocks
                .FirstOrDefault(block => block.Data is { Length: > Header + 6 });

            return record is not { Data: [0x55, 0x55, 0xFC or 0xFA, byte first, byte second, ..] }
                ? null
                : second == 0
                    ? first == 0 ? false : null
                    : first is >= (byte)'0' and <= (byte)'9' ? null : true;
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    private static LoadScript Commodore(string command) =>
        Basic("READY.", command, "RUN") with { EndsWhenTaken = true };

    // Loads at a prompt, then runs at it.
    private static LoadScript Basic(string prompt, string load, string run, params IEnumerable<StartupStep> before) =>
        new(load, [.. before, new(prompt, load + "\n"), new(prompt, run + "\n")]);

    private static LoadScript? ColorTape(MediaFile? file) => Kind(file) switch
    {
        BasicType => Basic("OK", "CLOAD", "RUN"),
        MachineType => Basic("OK", "CLOADM", "EXEC"),
        _ => null,
    };

    // AMSDOS looks for a name without a type as it is, then as .BAS and .BIN (CPC6128 User Instructions, AMSDOS headers).
    // A disk made to be started has DISC or DISK, or one program that the catalog shows; but a disk with CP/M's commands or
    // CP/M Plus itself, and what starts them on its system tracks, is CP/M's.
    private static LoadScript? CpcDisk(string path)
    {
        if (StartFile.Volume(path) is not { } volume || !volume.FileSystem.Contains("Amstrad CPC", StringComparison.Ordinal))
        {
            return null;
        }

        MediaFile[] files = [.. volume.List().Where(file => file.Path == file.Name)];
        if (volume.FileSystem.EndsWith("CPC system)", StringComparison.Ordinal)
            && files.Any(file => file.Type is "COM" or "EMS")
            && StartFile.HasCpcBoot(path))
        {
            return new("|CPM", [new("Ready", "|CPM\n")]);
        }

        string[] types = ["BAS", "", "BIN"];
        MediaFile[] programs = [.. files.Where(file => types.Contains(file.Type))];
        string? named = programs.Select(Stem).FirstOrDefault(name => name is "DISC" or "DISK");
        MediaFile[] shown = types
            .Select(type => programs.Where(file => !file.Hidden && file.Type == type).ToArray())
            .FirstOrDefault(ofType => ofType.Length != 0) ?? [];

        // A name without a type finds the file without one first, so a program is run by its whole name.
        string? name = named ?? (shown is [{ } only] ? only.Type.Length == 0 ? only.Name : $"{Stem(only)}.{only.Type}" : null);
        return name is null ? null : new($"RUN\"{name}\"", [new("Ready", $"RUN\"{name}\"\n")]);

        static string Stem(MediaFile file) => file.Type.Length == 0 ? file.Name : file.Name[..^(file.Type.Length + 1)];
    }

    // The first file by its name, words of the dictionary or bytes that go where they came from. What runs it is a word that
    // the tape doesn't tell. The typing waits until FORTH takes keys, as the screen has nothing on it to wait for.
    private static LoadScript? AceTape(string path)
    {
        if (StartFile.Extension(path) == "wav"
            || JupiterAceTape.Files(File.ReadAllBytes(path)) is not [(string name, bool isDictionary), ..]
            || name.Length == 0
            || name.AsSpan().ContainsAnyExceptInRange('!', '~'))
        {
            return null;
        }

        string command = isDictionary ? $"LOAD {name}" : $"0 0 BLOAD {name}";
        return new(command, [new(Prompt: null, command + "\n")]);
    }

    private static LoadScript CpcTape(bool hasDisks) => new("RUN\"",
    [
        .. hasDisks ? [new("Ready", "|TAPE\n")] : (IEnumerable<StartupStep>)[],
        new("Ready", "RUN\"\n"),
        new("Press PLAY then any key:", " ")
    ]);

    // BASIC keeps what the function keys type on the screen's last line, F1's color first.
    private static LoadScript? MsxTape(string path)
    {
        if (StartFile.Extension(path) != "cas") { return null; }
        LoadScript? script = MsxTapeFiles.First(File.ReadAllBytes(path)) switch
        {
            MsxTapeFile.Basic => Basic("Ok", "CLOAD", "RUN"),
            MsxTapeFile.Memory => new("BLOAD\"CAS:\",R", [new("Ok", "BLOAD\"CAS:\",R\n")]),
            MsxTapeFile.Text => new("RUN\"CAS:\"", [new("Ok", "RUN\"CAS:\"\n")]),
            _ => null,
        };

        return script is null ? null : script with { Footer = "color " };
    }

    // A disk with one BASIC program, or no BASIC and one in machine code, leaves no doubt which to run.
    private static LoadScript? ColorDisk(IReadOnlyList<MediaFile> files)
    {
        // OS-9's own disk starts with Extended Color BASIC's DOS command. Only its files are modules.
        if (files.Any(file => file.Type == "module" && file.Name.Equals("OS9Boot", StringComparison.OrdinalIgnoreCase)))
        {
            return new("DOS", [new("OK", "DOS\n")]);
        }

        MediaFile[] basic = [.. files.Where(file => Kind(file) == BasicType)];
        MediaFile[] machine = [.. files.Where(file => Kind(file) == MachineType)];
        return (basic, machine) switch
        {
            ([{ } only], _) => new($"RUN\"{only.Name}\"", [new("OK", $"RUN\"{only.Name}\"\n")]),
            ([], [{ } only]) => Basic("OK", $"LOADM\"{only.Name}\"", "EXEC"),
            _ => null,
        };
    }

    private static LoadScript? Trs80Tape(CatalogMachine machine, string path)
    {
        byte[] tape = File.ReadAllBytes(path);
        bool level1 = CassetteFormat.Detect(tape) == CassetteContents.Level1;
        if (machine.Id.EndsWith("-level1", StringComparison.Ordinal))
        {
            return level1 ? Basic(">", "CLOAD", "RUN") : null;
        }

        if (level1 || StartFile.Files(path).FirstOrDefault() is not { } file) { return null; }

        // The Model III and 4 ask for the tape's speed: a 1500 baud recording opens with $55, a 500 baud one with zeros.
        List<StartupStep> before = [];
        if (machine.Configuration["machine"] == "trs80-model3")
        {
            before.Add(new("Cass?|Cass ?", tape[0] == 0x55 ? "H" : "L"));
        }

        before.Add(new("MEM SIZE?|MEMORY SIZE?|MEMORY SIZE ?", "\n"));
        return file.Type switch
        {
            BasicType => Basic(">", "CLOAD", "RUN", before),

            // SYSTEM asks for the name and, once it is loaded, what to do, which / answers with the tape's own start.
            "SYSTEM" => new("SYSTEM", [.. before, new(">", "SYSTEM\n"), new("*?", file.Name + "\n"), new("*?", "/\n")]),
            _ => null,
        };
    }

    private static LoadScript? Model100Tape(string path)
    {
        // The menu's cursor starts on BASIC.
        return StartFile.Extension(path) == "ba" || StartFile.Files(path).FirstOrDefault()?.Type == BasicType
            ? Basic("Ok", "CLOAD", "RUN", new StartupStep("Select:", "\n", Starts: true, Again: true))
            : null;
    }

    // A file's type, whether it is in BASIC's tokens or its text.
    private static string? Kind(MediaFile? file) => file?.Type.Split(' ')[0];
}