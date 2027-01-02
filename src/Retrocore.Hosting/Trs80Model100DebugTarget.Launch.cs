// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Machines.Trs80Model100;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model100DebugTarget
{
    /// <summary>
    ///  The variable that names the folder of the Model 100's ROM dumps when a launch gives none.
    /// </summary>
    internal const string RomDirectoryVariable = "RETROCORE_TRS80M100_ROMS";

    /// <summary>
    ///  The Model 100's folder in the cache, where its tests find the ROMs too.
    /// </summary>
    internal const string RomFolder = "trs80m100-roms";

    // The names the ROMs go by: MAME's first, then the Bitchin100 wiki's zips' and the fixtures'.
    private static readonly string[] s_model100Roms = ["m100rom.m12", "m100.bin", "m100rom.bin"];
    private static readonly string[] s_tandy102Roms = ["m102rom.m12", "t102.bin", "t102_rom.bin", "m102rom.bin"];
    private static readonly string[] s_folders = ["trs80m100", "tandy102", "trs80m100-roms"];

    /// <summary>
    ///  Launches a Model 100 or Tandy 102 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM comes from the ROM library, unless <c>roms</c> is text, there is a <c>romDirectory</c> or <c>rom</c> names one.
    ///   <c>rom</c> names a ROM's file (a path, or a name in the ROM folder). Without it, <c>roms</c> as text chooses
    ///   (<see cref="LaunchRoms.Choose"/>): <c>dumps</c> finds the user's in <c>romDirectory</c>,
    ///   <c>RETROCORE_TRS80M100_ROMS</c> or the cache's <c>trs80m100-roms</c>, or that folder's <c>trs80m100</c>,
    ///   <c>tandy102</c> or <c>trs80m100-roms</c> folder, by MAME's name (<c>m100rom.m12</c>, <c>m102rom.m12</c>) or the
    ///   fixtures' (<c>m100.bin</c>, <c>t102.bin</c>); <c>sdk</c> builds it from the SDK's <c>Model100.asm</c> (in
    ///   <c>sdkRoms</c>, or beside the host), byte-identical to the US model's; and <c>auto</c>, the default,
    ///   takes a named folder's dump, else the cache's when it loads, else the SDK's build. <c>model</c> is
    ///   <c>100</c> or <c>102</c>, which picks the ROM to look for (the Model 100's when it is not given); with no
    ///   <c>model</c>, a ROM named by <c>rom</c> tells its model by its digest. <c>ramKilobytes</c> is 8, 16, 24 or 32 (the default), <c>optionRom</c> names an option ROM's file,
    ///   and <c>time</c> sets the clock (an ISO 8601 date and time; the host's local time by default).
    ///  </para>
    ///  <para>
    ///   <c>ramImage</c> names a file that keeps the RAM between sessions, as the Model 100's battery does: the fitted
    ///   RAM's bytes, from its first address to $FFFF. When it exists it is loaded before the power comes on, so the
    ///   ROM finds its RAM valid and carries on, the clock taken from <c>time</c> or the host; when it does not, the
    ///   machine cold-starts and the file is written. Either way the RAM is saved to it when the session ends or
    ///   another launch replaces it (see <see cref="SaveRecordings"/>), and at the recovery journal's checkpoints once
    ///   it has changed (see <see cref="CheckpointRecordings"/>). <c>coldStart</c>, true, starts from empty RAM even
    ///   when the file exists, and replaces it at the first journal checkpoint after the RAM changes, or when the
    ///   session ends.
    ///  </para>
    ///  <para>
    ///   <c>files</c> lists host files to put in RAM's directory, as <see cref="Model100Command.FromHost"/> reads
    ///   them: <c>.ba</c>, <c>.do</c> and <c>.co</c> files, BASIC text as <c>.bas</c>, and text as <c>.txt</c>. The ROM
    ///   runs to its menu first, and the menu is drawn again with them; one of a name already in RAM replaces it.
    ///  </para>
    ///  <para>
    ///   <c>cassette</c> puts a WAV file's tape, or a <c>.ba</c>, <c>.do</c> or <c>.co</c> file's
    ///   (<see cref="Insert"/>), in the recorder, to play when the ROM runs the motor, as <c>CLOAD</c> does;
    ///   <c>fastCassette</c>, true by default, runs the machine as fast as it can while the motor moves a tape;
    ///   <c>sound</c> is <c>speaker</c> (the default) or <c>off</c>.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, powered on.</returns>
    /// <exception cref="ArgumentException">An argument is invalid or the ROM is missing.</exception>
    internal static Trs80Model100DebugTarget Launch(JsonObject args)
    {
        Trs80Model100Variant? model = args.String("model") switch
        {
            null => null,
            "100" or "m100" or "model100" => Trs80Model100Variant.Model100,
            "102" or "t102" or "tandy102" => Trs80Model100Variant.Tandy102,
            _ => throw new ArgumentException("model must be 100 or 102.")
        };

        if (args["rom"] is not null) { args = LaunchRoms.WithoutSets(args); }
        LibraryRoms? library = args["rom"] is null ? LibraryRoms.For(args) : null;
        (byte[] rom, bool sdk) = library is not null
            ? (library.Choose(args, model == Trs80Model100Variant.Tandy102 ? "tandy102" : "trs80-model100").Read("rom"), false)
            : Rom(args, model ?? Trs80Model100Variant.Model100);

        byte[]? option = args.String("optionRom") is { } optionPath ? ReadRom(optionPath, "option ROM") : null;

        Trs80Model100Configuration configuration = new()
        {
            RamKilobytes = args.Int("ramKilobytes") ?? 32,
            StartTime = args.String("time") is { } time ? ParseTime(time) : null
        };

        if (configuration.RamKilobytes is not (8 or 16 or 24 or 32))
        {
            throw new ArgumentException("ramKilobytes must be 8, 16, 24 or 32.");
        }

        Trs80Model100Machine machine = new(configuration, new(rom, option), model);

        // Its software ends lines with a carriage return alone.
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort, feedsAfterReturn: true);
        Trs80Model100DebugTarget target = new(machine) { Library = library, SdkRoms = sdk };
        if (args.String("ramImage") is { } image)
        {
            string path = Path.GetFullPath(image);
            MediaLibraries.RefuseNew(path, "keep ramImage somewhere else");
            if (File.Exists(path) && args.Bool("coldStart") != true)
            {
                byte[] ram = File.ReadAllBytes(path);
                int size = configuration.RamKilobytes * 1024;
                if (ram.Length != size)
                {
                    throw new ArgumentException(
                        $"The RAM image {path} has {ram.Length} bytes; a {configuration.RamKilobytes} KB machine's has {size}.");
                }

                machine.LoadRam(ram);
                machine.PowerOn();
            }

            target._ramImagePath = path;

            // A checkpoint writes the image once the RAM differs from the launch's.
            target._savedRam = machine.SaveRam();
        }

        target.FastCassette = args.Bool("fastCassette") ?? true;
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        if (args.String("tpdd") is { } disk) { target.InsertDisk(disk); }

        if (args["files"] is { } files)
        {
            target.PlaceFiles(files as JsonArray ?? throw new ArgumentException("files must be a list of paths."));
        }

        return target;
    }

    /// <summary>
    ///  Finds a ROM dump in a folder or its MAME and fixture folders.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="names">The names to look for, in order.</param>
    /// <returns>The path, or null.</returns>
    internal static string? FindRom(string directory, IReadOnlyList<string> names)
    {
        foreach (string name in names)
        {
            foreach (string folder in s_folders.Prepend(""))
            {
                string path = Path.Join(directory, folder, name);
                if (File.Exists(path)) { return path; }
            }
        }

        return null;
    }

    // Runs the ROM to its menu, so RAM's directory is set up, writes each file into it, then resets the machine, so the
    // menu is drawn again with them. Each file is read and named before any is written; one that then does not go in
    // fails the launch, which leaves this machine unused.
    private void PlaceFiles(JsonArray files)
    {
        List<(string Name, byte[] Bytes)> read = [];
        foreach (JsonNode? file in files)
        {
            string path = file?.GetValueKind() == System.Text.Json.JsonValueKind.String
                ? Path.GetFullPath(file.GetValue<string>())
                : throw new ArgumentException("files must be a list of paths.");

            if (!File.Exists(path)) { throw new ArgumentException($"The file {path} does not exist."); }
            read.Add(Model100Command.FromHost(path));
        }

        Boot(BootSeconds);
        Model100Files ram = new(BasicMemory);
        foreach ((string name, byte[] bytes) in read)
        {
            try
            {
                ram.Write(name, bytes);
            }
            catch (Exception exception) when (exception is InvalidOperationException or InvalidDataException or ArgumentException)
            {
                throw new ArgumentException($"{name} cannot go into RAM: {exception.Message}", exception);
            }
        }

        _machine.PowerOn();
    }

    // The main ROM, and whether the SDK built it: rom's file, else the dumps or the SDK's build as roms chooses.
    private static (byte[] Rom, bool Sdk) Rom(JsonObject args, Trs80Model100Variant model)
    {
        if (args.String("rom") is { } named)
        {
            string? roms = args.String("roms");
            if (roms is not (null or "auto" or "sdk" or "dumps"))
            {
                throw new ArgumentException("roms must be auto, sdk or dumps.");
            }

            if (roms == "sdk")
            {
                throw new ArgumentException("rom names a dump, and roms is sdk, which builds the ROM from its source: drop rom, or set roms to auto or dumps.");
            }

            // A path, or a name in the ROM folder or its MAME and fixture folders.
            string? found = File.Exists(named)
                ? named
                : LaunchRoms.Folders(args, RomDirectoryVariable, RomFolder)
                    .Select(folder => FindRom(folder, [named]))
                    .FirstOrDefault(path => path is not null);

            return (ReadRom(found ?? named, "ROM"), false);
        }

        string[] names = model == Trs80Model100Variant.Tandy102 ? s_tandy102Roms : s_model100Roms;
        string machineName = model == Trs80Model100Variant.Tandy102 ? "Tandy 102" : "Model 100";
        (byte[] rom, string? folder) = LaunchRoms.Choose(
            args,
            RomDirectoryVariable,
            RomFolder,
            dumps => LaunchRoms.Load(() => DumpRom(dumps, names, machineName), $"the {machineName}'s ROM"),
            () => SdkRom(args, model));

        return (rom, folder is null);
    }

    // The model's dump in a folder or its MAME and fixture folders.
    private static byte[] DumpRom(string folder, string[] names, string machineName)
    {
        string path = FindRom(folder, names)
            ?? throw new ArgumentException($"The {machineName}'s ROM is missing from {folder}; it needs one of {string.Join(", ", names)}.");

        return ReadRom(path, "ROM");
    }

    // The ROM the SDK's source builds for a model, byte-identical to the US Model 100's or Tandy 102's.
    private static byte[] SdkRom(JsonObject args, Trs80Model100Variant model)
    {
        string source = Path.Join(Trs80Model100SdkModules.SourceDirectory(args.FullPath("sdkRoms")), Trs80Model100SdkModules.Source);
        if (!SdkFiles.Exists(source))
        {
            throw SdkFiles.NoSource(source, $"The SDK's Model 100 ROM source {source} is missing.");
        }

        return Trs80Model100SdkModules.Assemble(source, model).Sections[0].Bytes.ToArray();
    }

    private static byte[] ReadRom(string path, string what)
    {
        if (!File.Exists(path))
        {
            throw new ArgumentException($"The {what} {path} does not exist.");
        }

        byte[] bytes = File.ReadAllBytes(path);
        bool fits = what == "ROM" ? bytes.Length == Trs80Model100Roms.RomSize : bytes.Length is > 0 and <= Trs80Model100Roms.RomSize;
        if (!fits)
        {
            throw new ArgumentException($"The {what} {path} must be {(what == "ROM" ? "" : "1 to ")}{Trs80Model100Roms.RomSize} bytes.");
        }

        return bytes;
    }

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 2026-11-26T09:30:00.");

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the ROM has set up its RAM.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * Trs80Model100Timing.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }
}
