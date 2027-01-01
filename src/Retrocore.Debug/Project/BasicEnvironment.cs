// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>basic</c> environment: a PET, Commodore 64 or VIC-20 program as a PRG whose BASIC line <c>SYS</c>es it,
///  loaded from a tape, or from a disk, and started with <c>RUN</c>.
/// </summary>
/// <remarks>
///  <para>
///   Its file, <c>&lt;name&gt;.prg</c>, loads at BASIC's start (<see cref="BasicStart"/>), <c>$0401</c> on a PET,
///   <c>$0801</c> on the 64 and <c>$1001</c>, <c>$0401</c> or <c>$1201</c> on a VIC-20, by its RAM: the line <c>10 SYS&lt;entry&gt;</c>, then zeros to the map's load address, then the
///   program. It goes on a TAP tape, <c>&lt;name&gt;.tap</c>, which plays from the SDK's sources alone, and on a CBM DOS
///   2 disk, <c>&lt;name&gt;.d64</c>, for the PET's 4040 or the 64's or VIC-20's 1541, each under the name
///   <see cref="ProgramName"/> gives. A launch boots the tape: it types <c>LOAD</c> at BASIC's prompt with PLAY down,
///   and <c>RUN</c> once the program has loaded. A target whose <c>image</c> gives <c>"boot": "disk"</c> boots the disk
///   instead, in device 8, with <c>LOAD"&lt;NAME&gt;",8</c>; the drive runs MAME's dumps of its ROMs where the launch
///   finds them, and the SDK's build of them otherwise. <c>"image": false</c> leaves the tape and the disk out.
///  </para>
///  <para>
///   A target that boots its disk takes BASIC sources (<c>"kind": "basic"</c>) too: each goes on the disk as a PRG in
///   the machine's BASIC, loading at BASIC's start, named for its file up to its first dot, in capitals (cut to 16).
///   With them the program's PRG has no BASIC line: it is its bytes at the map's load address, which a BASIC program
///   loads with <c>LOAD"&lt;NAME&gt;",8,1</c> and calls with <c>SYS</c>, and which must be clear of the BASIC
///   programs. So the project's <c>entry</c> must be one of them, for which a launch types <c>LOAD"&lt;NAME&gt;",8</c>
///   and <c>RUN</c>.
///  </para>
/// </remarks>
internal sealed class BasicEnvironment : TargetEnvironment
{
    /// <summary>
    ///  The boot media set of the drive the disk boots in.
    /// </summary>
    internal const string DriveRoms = "c4040";

    /// <summary>
    ///  The disk's ID, which CBM DOS writes beside its name.
    /// </summary>
    internal const string DiskId = "RC";

    /// <summary>
    ///  Where BASIC's program starts on the Commodore 64, which its PRG loads at.
    /// </summary>
    internal const int C64BasicStart = 0x0801;

    /// <summary>
    ///  Where BASIC's program starts on a VIC-20 with no expansion, in its own RAM.
    /// </summary>
    internal const int Vic20BasicStart = 0x1001;

    /// <summary>
    ///  Where BASIC's program starts on a VIC-20 with the 3K expansion alone, in the 3K.
    /// </summary>
    internal const int Vic20With3KBasicStart = 0x0401;

    /// <summary>
    ///  Where BASIC's program starts on a VIC-20 with RAM in block 1, after the screen, which that RAM moves to
    ///  <c>$1000</c>.
    /// </summary>
    internal const int Vic20ExpandedBasicStart = 0x1201;

    // The most characters a CBM file name, and a tape's, has.
    private const int NameLength = 16;

    /// <inheritdoc/>
    internal override string Name => "basic";

    /// <inheritdoc/>
    internal override bool TakesBasic => true;

    /// <inheritdoc/>
    internal override string BasicProgramName(string path) => BasicName(path);

    /// <inheritdoc/>
    internal override BasicDialect? BasicDialectOf(ProjectTarget target) => Dialect(target);

    /// <inheritdoc/>
    internal override string NoFiles => "the 'basic' environment puts only its program on its tape and disk, so it takes no 'files'";

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Boots { get; } = ["tape", "disk"];

    /// <inheritdoc/>
    internal override bool TakesBootImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A tape plays about 56 of the program's bytes a second, as each block is written twice, so the largest program
    ///   a 32K PET holds, 31K, plays for nearly ten of the machine's minutes; a launch that has not started the program
    ///   in twenty has failed, such as at a tape or disk error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 1200;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".prg", ".tap", ".d64"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape goes in cassette 1 with PLAY down, with no disk units, not even a BASIC 4 PET's 4040. The disk goes
    ///   in unit 8, connected for the launch, with the 4040's ROMs found by their hashes in the target's
    ///   <c>bootImage</c>, the launch's <c>romDirectory</c> and the <c>c4040</c> folder beside it,
    ///   <c>RETROCORE_PET_ROMS</c> and <c>RETROCORE_CACHE</c>, and copied to <c>obj/&lt;target&gt;/media/c4040/</c>
    ///   under their usual names; a launch that gives <c>driveRomDirectory</c> takes the ROMs from there instead.
    ///   Without them, and with no <c>bootImage</c>, the drive runs the SDK's build of its ROMs. BASIC 1's PET, whose
    ///   IEEE-488 routines stop disk drives working, boots only its tape.
    ///  </para>
    ///  <para>
    ///   On the 64 and the VIC-20 the tape goes in the Datasette with no drive connected, and the disk in a 1541
    ///   connected as device 8, which runs MAME's <c>c1541</c> set from the launch's <c>driveRomDirectory</c>, else
    ///   the target's <c>bootImage</c>, which must hold it, else, on the 64, the ROM library's ROMs, and
    ///   on the VIC-20, or a 64 whose <c>roms</c> is text or that has a <c>romDirectory</c>, the folders the launch
    ///   searches or the SDK's build. A VIC-20's <c>ramExpansion</c> places BASIC, so a launch that gives
    ///   another expansion than the target's is refused; a target that gives one runs it over its machine file's, and
    ///   one that gives none is refused when its machine file saved one.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        string where = $"{target.Project.File}: target {target.Name}";
        if (SerialBus(target))
        {
            foreach (string option in (string[])["cassette", "disks", "diskUnits", "diskModel"])
            {
                if (launch.ContainsKey(option))
                {
                    throw new ProjectException(
                        $"{where}: a basic target boots its own tape or disk, so its options and its launch cannot give '{option}'.");
                }
            }

            // A VIC-20's RAM places BASIC, so the machine runs the expansion the program was built for: a launch may
            // not give another. The launch has the target's where it gives none, as ProjectLaunch copies the target's
            // options in, and none or null is no expansion, as the VIC-20's launch reads it. Where the launch has no
            // ramExpansion at all, the target's machine file's applies, which must be the same.
            if (target.Machine.Family == "vic20")
            {
                string built = Text(target.Options, "ramExpansion", where) ?? "none";
                string given = Text(launch, "ramExpansion", where) ?? "none";
                if (given != built)
                {
                    throw new ProjectException(
                        $"{where}: its program is built for the VIC-20's '{built}' RAM expansion, which places BASIC, so its launch cannot give another 'ramExpansion'.");
                }

                if (!launch.ContainsKey("ramExpansion") && SavedExpansion(launch, where) is { } saved && saved != built)
                {
                    throw new ProjectException(
                        $"{where}: its program is built for the VIC-20's '{built}' RAM expansion, which places BASIC, but its machine file runs '{saved}'; set the target's 'ramExpansion' option to '{saved}', or change the machine file.");
                }
            }

            JsonArray units = [];
            if (target.ImageBoot == "disk") { units.Add((JsonNode)8); }
            launch["diskUnits"] = units;
            if (target.ImageBoot != "disk" || launch.String("driveRomDirectory") is { Length: > 0 }) { return; }
            if (target.BootImage is { } folder)
            {
                // A folder the target names must hold the 1541's ROMs, as a PET's must hold the 4040's.
                if (Vic20DebugTarget.LoadDiskRoms(folder).GetValueOrDefault("1541") is null)
                {
                    throw new ProjectException(
                        $"{where}: it boots its 1541 disk, but its 'bootImage', {folder}, does not hold MAME's c1541 set (325302-01 and 901229-06).");
                }

                launch["driveRomDirectory"] = folder;
            }

            return;
        }

        foreach (string option in (string[])["cassette1", "disks", "diskUnits", "diskModel"])
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{where}: a basic target boots its own tape or disk, so its options and its launch cannot give '{option}'.");
            }
        }

        // A tape boot gives no disk units, where a BASIC 4 PET would otherwise get its 4040: Skip takes the tape only
        // with no drive on the bus, and Normal and Fast boot the same machine as Skip.
        if (target.ImageBoot != "disk")
        {
            launch["diskUnits"] = new JsonArray();
            return;
        }

        launch["diskUnits"] = new JsonArray(8);
        if (launch.String("driveRomDirectory") is { Length: > 0 }) { return; }

        BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, DriveRoms);
        List<string> roots = BootMedia.Roots(set, target.BootImage, launch.String("romDirectory"));
        Dictionary<string, string>? found = BootMedia.Find(set, roots);
        if (found is null)
        {
            // Without MAME's c4040 set, the drive runs the SDK's build of its ROMs, as the launch does, unless the
            // target named a folder for them, whose missing or wrong ROMs are then the error.
            string sdk = PetDebugTarget.SdkDirectory(launch.FullPath("sdkRoms"));
            if (target.BootImage is null && Cbm4040SdkModules.HasSources(Path.Join(sdk, "Ieee488"))) { return; }
            throw new ProjectException($"{where}: it boots its 4040 disk, but {BootMedia.Missing(set, roots)}.");
        }

        launch["driveRomDirectory"] = BootMedia.Gather(set, found, Path.Join(target.Project.Intermediate, target.Name, "media"));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 1's PET cannot boot the disk, as its IEEE-488 routines have the bug that stops disk drives working, and a
    ///   target that boots the disk may name a folder, of its drive's ROMs, in <c>bootImage</c>; a tape target never
    ///   reads it.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        if (target.ImageBoot == "disk" && target.Machine.Id == "pet2001")
        {
            yield return "BASIC 1's IEEE-488 routines have the bug that stops disk drives working, so it cannot boot its 4040 disk; boot the tape, or target a PET with BASIC 2 or 4";
        }

        if (target.ImageBoot == "disk" && target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of the {Drive(target)}'s ROMs";
        }

        if (target.BasicFiles().Count == 0) { yield break; }
        if (!target.BuildsImage)
        {
            yield return "its basic sources go on its disk, which \"image\": false leaves out";
        }
        else if (target.ImageBoot != "disk")
        {
            yield return "its basic sources go on its disk, which a launch boots only with \"image\": { \"boot\": \"disk\" }";
        }

        // The program then has no BASIC line to start it, so one of the BASIC programs must.
        if (target.BasicEntry is null)
        {
            yield return "its program has no BASIC line with basic sources, so the project's 'entry' must be one of them, which a launch LOADs and RUNs";
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string name = ProgramName(target);
        byte video = Text(target.Options, "video", $"{target.Project.File}: target {target.Name}") == "pal" ? TapFormat.Pal : TapFormat.Ntsc;
        byte[] prg = Program(build);
        string file = Beside(build, ".prg");
        File.WriteAllBytes(file, prg);
        if (!target.BuildsImage)
        {
            return new(file, "PRG", Image: null, ImageKind: null, "load it as a program file, and RUN it");
        }

        // The tape's TAP image names the machine it is for, and its video, whose clock its pulses are counted in: the
        // 64's and the VIC-20's launches default to NTSC.
        string tap = Beside(build, ".tap");
        CommodoreTape tape = PetSysProgram.ToTape(name, prg);
        byte[] tapBytes = target.Machine.Family switch
        {
            "c64" => TapFormat.Write(tape.Pulses, TapFormat.C64Machine, video),
            "vic20" => TapFormat.Write(tape.Pulses, TapFormat.Vic20Machine, video),
            _ => TapFormat.Write(tape.Pulses)
        };

        File.WriteAllBytes(tap, tapBytes);
        CbmDosDisk disk = CbmDosDisk.Format(name, DiskId);
        disk.AddProgram(name, prg);
        AddBasic(build, disk, name);
        string d64 = Beside(build, ".d64");
        File.WriteAllBytes(d64, disk.ToD64());
        string drive = Drive(target);
        string machine = target.Machine.Family switch
        {
            "c64" => "64",
            "vic20" => "VIC-20",
            _ => "PET"
        };

        // With a BASIC entry, which loads the program itself, the tape's PRG has no BASIC line to start it.
        string disked = target.BasicEntry is { } entry
            ? $"LOAD\"{BasicName(entry)}\",8 and RUN, in a {drive} with its ROMs"
            : $"LOAD\"{name}\",8 and RUN, in a {drive} with its ROMs; the tape is {Path.GetFileName(tap)}";

        return target.ImageBoot == "disk"
            ? new(file, "PRG", d64, $"{drive} disk (D64)", disked)
            : new(file, "PRG", tap, $"{machine} tape (TAP)", $"LOAD and RUN from the tape; the {drive} disk is {Path.GetFileName(d64)}");
    }

    /// <summary>
    ///  Gets where BASIC's program starts on a target's machine, which its PRG loads at.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>
    ///  <c>$0801</c> on the 64; on a VIC-20 <c>$1201</c> with RAM in block 1, <c>$0401</c> with the 3K expansion alone
    ///  and <c>$1001</c> with none; and <c>$0401</c> on every PET.
    /// </returns>
    internal static int BasicStart(ProjectTarget target) => target.Machine.Family switch
    {
        "c64" => C64BasicStart,
        "vic20" => TargetDefines.RamKilobytes(target) switch
        {
            > 8 => Vic20ExpandedBasicStart,
            > 5 => Vic20With3KBasicStart,
            _ => Vic20BasicStart
        },
        _ => PetSysProgram.BasicStart
    };

    /// <summary>
    ///  Builds a target's program file: BASIC's line that SYSes its entry, then zeros to its load address, then its
    ///  bytes, behind the load address, BASIC's start (<see cref="BasicStart"/>); or, with BASIC sources, which load
    ///  and SYS it, its bytes alone behind its own load address.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The PRG's bytes.</returns>
    /// <exception cref="ProjectException">The program starts before the BASIC line ends.</exception>
    internal static byte[] Program(TargetBuild build)
    {
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        if (build.Target.BasicFiles().Count != 0)
        {
            // A BASIC program loads this one with LOAD"<NAME>",8,1, at its own address, and SYSes it.
            byte[] plain = new byte[2 + bytes.Length];
            plain[0] = (byte)start;
            plain[1] = (byte)(start >> 8);
            bytes.CopyTo(plain, 2);
            return plain;
        }

        int basic = BasicStart(build.Target);
        byte[] stub = PetSysProgram.Stub(build.Entry, basicStart: basic);
        int end = PetSysProgram.StubEnd(build.Entry, basicStart: basic);
        if (start < end)
        {
            throw new ProjectException(
                $"{build.Target.Project.File}: target {build.Target.Name}: the program starts at ${start:X4}, inside the BASIC line that SYSes it, which ends at ${end - 1:X4}.");
        }

        byte[] prg = new byte[2 + start + bytes.Length - basic];
        stub.CopyTo(prg, 0);
        bytes.CopyTo(prg, 2 + start - basic);
        return prg;
    }

    /// <summary>
    ///  Gets the BASIC a target's machine has: the 64's, the VIC-20's, or the PET's BASIC 1, 2 or 4 by its model.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The dialect.</returns>
    internal static BasicDialect Dialect(ProjectTarget target) => target.Machine.Family switch
    {
        "c64" => BasicDialect.C64Basic,
        "vic20" => BasicDialect.Vic20Basic,
        _ => target.Machine.Id switch
        {
            "pet2001" => BasicDialect.PetBasic1,
            "pet2001-basic2" => BasicDialect.PetBasic,
            _ => BasicDialect.PetBasic4
        }
    };

    /// <summary>
    ///  Gets a BASIC source's PRG: its load address, BASIC's start, then the program as BASIC keeps it there.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="path">The source's full path.</param>
    /// <returns>The PRG's bytes.</returns>
    /// <exception cref="ProjectException">The source names another dialect, or has errors.</exception>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be read.</exception>
    internal static byte[] BasicPrg(ProjectTarget target, string path)
    {
        int start = BasicStart(target);
        byte[] image = BasicSources.Read(target, path, Dialect(target)).ToImage(address: start);
        byte[] prg = new byte[2 + image.Length];
        prg[0] = (byte)start;
        prg[1] = (byte)(start >> 8);
        image.CopyTo(prg, 2);
        return prg;
    }

    /// <summary>
    ///  Gets the name a BASIC source has on the disk: its file's name up to its first dot, in capitals, its letters,
    ///  digits and <c>-</c>, cut to 16.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none is left.</returns>
    internal static string BasicName(string path)
    {
        string name = new([.. BasicSources.Stem(path).ToUpperInvariant().Where(character => character is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '-')]);
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    // Adds a target's BASIC sources to its disk, each a PRG at BASIC's start, checking that the program is clear of the
    // longest of them.
    private static void AddBasic(TargetBuild build, CbmDosDisk disk, string program)
    {
        ProjectTarget target = build.Target;
        string where = $"{target.Project.File}: target {target.Name}";
        HashSet<string> names = [program];
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        foreach (string source in target.BasicFiles())
        {
            string name = BasicName(source);
            if (!names.Add(name))
            {
                throw new ProjectException($"{where}: two files on the disk are named {name}, one of them {source}; rename the BASIC source.");
            }

            byte[] prg = BasicPrg(target, source);
            int end = BasicStart(target) + prg.Length - 2;
            if (start < end && start + bytes.Length > BasicStart(target))
            {
                throw new ProjectException(
                    $"{where}: the program loads at ${start:X4}, where BASIC keeps {name}, from ${BasicStart(target):X4} to ${end - 1:X4}; give the target's memoryMap a load clear of it.");
            }

            disk.AddProgram(name, prg);
        }
    }

    // Whether a target's machine has the serial bus, the 64 or the VIC-20, whose disk is a 1541's, not the PET's 4040's.
    private static bool SerialBus(ProjectTarget target) => target.Machine.Family is "c64" or "vic20";

    // The drive a target's disk is for: the PET's 4040, or the 64's or VIC-20's 1541.
    private static string Drive(ProjectTarget target) => SerialBus(target) ? "1541" : "4040";

    // An option's text, null when it is missing or null, or a number's or a boolean's JSON.
    private static string? Text(JsonObject options, string name, string where)
    {
        try
        {
            return options.String(name);
        }
        catch (ArgumentException exception)
        {
            throw new ProjectException($"{where}: {exception.Message}");
        }
    }

    // The RAM expansion a launch's machine file saved, "none" for one that saved none, or null with no file to read; a
    // file that cannot be read, or whose expansion is not a value, is the launch's to report. A relative path is the
    // workspace's, as MachineFileStart reads it.
    private static string? SavedExpansion(JsonObject launch, string where)
    {
        if (Text(launch, "machineFile", where) is not { } given) { return null; }
        string path = Path.IsPathFullyQualified(given)
            ? given
            : Path.GetFullPath(given, Text(launch, "workspaceFolder", where) ?? Environment.CurrentDirectory);

        if (!File.Exists(path)) { return null; }
        try
        {
            return MachineFile.Read(path).Options.String("ramExpansion") ?? "none";
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets the name of a target's program on its tape and disk: its project's name in capitals, its letters, digits,
    ///  <c>-</c> and <c>.</c>, which CBM DOS takes in a name and a PET's, 64's or VIC-20's keyboard types, cut to 16.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(character => character is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '-' or '.')]);
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }
}
