// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>basic</c> environment: a PET or Commodore 64 program as a PRG whose BASIC line <c>SYS</c>es it, loaded from
///  a tape, or from a disk, and started with <c>RUN</c>.
/// </summary>
/// <remarks>
///  <para>
///   Its file, <c>&lt;name&gt;.prg</c>, loads at BASIC's start (<see cref="BasicStart"/>), <c>$0401</c> on a PET and
///   <c>$0801</c> on the 64: the line <c>10 SYS&lt;entry&gt;</c>, then zeros to the map's load address, then the
///   program. It goes on a TAP tape, <c>&lt;name&gt;.tap</c>, which plays from the SDK's sources alone, and on a CBM DOS
///   2 disk, <c>&lt;name&gt;.d64</c>, for the PET's 4040 or the 64's 1541, each under the name
///   <see cref="ProgramName"/> gives. A launch boots the tape: it types <c>LOAD</c> at BASIC's prompt with PLAY down,
///   and <c>RUN</c> once the program has loaded. A target whose <c>image</c> gives <c>"boot": "disk"</c> boots the disk
///   instead, in device 8, with <c>LOAD"&lt;NAME&gt;",8</c>; the drive runs MAME's dumps of its ROMs where the launch
///   finds them, and the SDK's build of them otherwise. <c>"image": false</c> leaves the tape and the disk out.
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

    // The most characters a CBM file name, and a tape's, has.
    private const int NameLength = 16;

    /// <inheritdoc/>
    internal override string Name => "basic";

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
    ///   On the 64 the tape goes in the Datasette with no drive connected, and the disk in a 1541 connected as device
    ///   8, which runs MAME's <c>c1541</c> set from the launch's <c>driveRomDirectory</c>, else the target's
    ///   <c>bootImage</c>, which must hold it, else the folders the 64's launch searches, and the SDK's build of its
    ///   ROMs otherwise.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        string where = $"{target.Project.File}: target {target.Name}";
        if (target.Machine.Family == "c64")
        {
            foreach (string option in (string[])["cassette", "disks", "diskUnits", "diskModel"])
            {
                if (launch.ContainsKey(option))
                {
                    throw new ProjectException(
                        $"{where}: a basic target boots its own tape or disk, so its options and its launch cannot give '{option}'.");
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
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string name = ProgramName(target);
        byte[] prg = Program(build);
        string file = Beside(build, ".prg");
        File.WriteAllBytes(file, prg);
        if (!target.BuildsImage)
        {
            return new(file, "PRG", Image: null, ImageKind: null, "load it as a program file, and RUN it");
        }

        // The tape's TAP image names the machine it is for, whose clock its pulses are counted in; the 64's launch
        // defaults to an NTSC machine.
        bool c64 = target.Machine.Family == "c64";
        string tap = Beside(build, ".tap");
        CommodoreTape tape = PetSysProgram.ToTape(name, prg);
        File.WriteAllBytes(tap, c64 ? TapFormat.Write(tape.Pulses, TapFormat.C64Machine, TapFormat.Ntsc) : TapFormat.Write(tape.Pulses));
        CbmDosDisk disk = CbmDosDisk.Format(name, DiskId);
        disk.AddProgram(name, prg);
        string d64 = Beside(build, ".d64");
        File.WriteAllBytes(d64, disk.ToD64());
        string drive = Drive(target);
        string machine = c64 ? "64" : "PET";
        return target.ImageBoot == "disk"
            ? new(file, "PRG", d64, $"{drive} disk (D64)", $"LOAD\"{name}\",8 and RUN, in a {drive} with its ROMs; the tape is {Path.GetFileName(tap)}")
            : new(file, "PRG", tap, $"{machine} tape (TAP)", $"LOAD and RUN from the tape; the {drive} disk is {Path.GetFileName(d64)}");
    }

    /// <summary>
    ///  Gets where BASIC's program starts on a target's machine, which its PRG loads at.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns><c>$0801</c> on the 64, and <c>$0401</c> on every PET.</returns>
    internal static int BasicStart(ProjectTarget target) =>
        target.Machine.Family == "c64" ? C64BasicStart : PetSysProgram.BasicStart;

    /// <summary>
    ///  Builds a target's program file: BASIC's line that SYSes its entry, then zeros to its load address, then its
    ///  bytes, behind the load address, BASIC's start (<see cref="BasicStart"/>).
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The PRG's bytes.</returns>
    /// <exception cref="ProjectException">The program starts before the BASIC line ends.</exception>
    internal static byte[] Program(TargetBuild build)
    {
        (int start, byte[] bytes) = ProjectBuild.Image(build);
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

    // The drive a target's disk is for: the PET's 4040 or the 64's 1541.
    private static string Drive(ProjectTarget target) => target.Machine.Family == "c64" ? "1541" : "4040";

    /// <summary>
    ///  Gets the name of a target's program on its tape and disk: its project's name in capitals, its letters, digits,
    ///  <c>-</c> and <c>.</c>, which CBM DOS takes in a name and a PET's or 64's keyboard types, cut to 16.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(character => character is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '-' or '.')]);
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }
}
