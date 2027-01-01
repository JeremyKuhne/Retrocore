// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media.Fat;
using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>msdos</c> environment: an 8088 program as a <c>.COM</c> file, which the DOS loads at offset <c>$0100</c> of a
///  segment that it picks: PC DOS on the IBM PC, the PC AT, its clone and the PCjr, and Tandy's MS-DOS on the Tandy
///  1000 and 1000 SX.
/// </summary>
/// <remarks>
///  <para>
///   Its file, <c>&lt;name&gt;.com</c>, is the program's bytes from <c>$0100</c>, where the DOS starts it, so the program
///   starts at its entry or with a <c>JMP</c> to it. The DOSes are not SDK sources, so the disk, <c>&lt;name&gt;.img</c>,
///   is made from the machine's DOS disk, found by its hash (<see cref="BootMedia"/>): it keeps the DOS's own three
///   files, <c>IBMBIO.COM</c>, <c>IBMDOS.COM</c> and <c>COMMAND.COM</c>, as the DOS's utilities leave little room, and has
///   the program, the target's <c>files</c> under their names, and an <c>AUTOEXEC.BAT</c> that runs the program. Without
///   the DOS's disk the build fails naming it, as a launch does, or with <c>--allow-missing-media</c> writes the program
///   alone. A launch puts the disk in drive A and boots it, without the BIOS's memory test, until the DOS starts the
///   program.
///  </para>
/// </remarks>
internal sealed partial class MsdosEnvironment : TargetEnvironment
{
    /// <summary>
    ///  Where in its segment the DOS loads a <c>.COM</c> program and starts it.
    /// </summary>
    internal const int LoadAddress = 0x0100;

    /// <summary>
    ///  The most characters a file's name has, before its extension.
    /// </summary>
    internal const int NameLength = 8;

    // The file the DOS runs once it has started.
    private const string StartFile = "AUTOEXEC.BAT";

    // The boot media sets each machine's disk may be built from, the first found taken.
    private static readonly Dictionary<string, string[]> s_sets = new(StringComparer.Ordinal)
    {
        ["ibmpc"] = ["pcdos210", "pcdos330"],
        ["ibmpcat"] = ["pcdos330"],
        ["clone286"] = ["pcdos330"],
        ["pcjr"] = ["pcdos210"],
        ["tandy1000"] = ["msdos320-tandy1000"],
        ["tandy1000sx"] = ["msdos320-tandy1000"]
    };

    // COMMAND.COM's own commands, which it runs before it looks for a file, and the names of the DOS's three files: names
    // the program cannot have.
    private static readonly HashSet<string> s_commands =
    [
        with(StringComparer.Ordinal),
        "BREAK", "CALL", "CD", "CHCP", "CHDIR", "CLS", "COMMAND", "COPY", "CTTY", "DATE", "DEL", "DIR", "ECHO", "ERASE",
        "EXIT", "FOR", "GOTO", "IBMBIO", "IBMDOS", "IF", "MD", "MKDIR", "PATH", "PAUSE", "PROMPT", "RD", "REM", "REN",
        "RENAME", "RMDIR", "SET", "SHIFT", "TIME", "TYPE", "VER", "VERIFY", "VOL"
    ];

    // The names of the DOS's devices, which no file can have, whatever its extension.
    private static readonly HashSet<string> s_devices =
    [
        with(StringComparer.Ordinal),
        "AUX", "COM1", "COM2", "COM3", "COM4", "CON", "LPT1", "LPT2", "LPT3", "NUL", "PRN"
    ];

    /// <inheritdoc/>
    internal override string Name => "msdos";

    /// <inheritdoc/>
    internal override bool TakesFiles => true;

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    internal override bool TakesBootImage => true;

    /// <inheritdoc/>
    internal override bool NeedsUsersMedia => true;

    /// <inheritdoc/>
    internal override bool BuildsFor(CatalogMachine machine) => s_sets.ContainsKey(machine.Id);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine starts the program in 10 to 20 of its seconds; a launch that has not in 90 has failed, such as at a
    ///   disk error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 90;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".com", ".img"];

    /// <inheritdoc/>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        string program = ProgramName(target);
        if (s_commands.Contains(program) || s_devices.Contains(program))
        {
            yield return $"its program would be {program}.COM, but {program} is a name of the DOS's own; give the project another 'name'";
        }

        if (target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of its DOS disk";
        }

        HashSet<string> used = [with(StringComparer.Ordinal), .. DosBootDisk.SystemFiles, StartFile, $"{program}.COM"];
        foreach (TargetFile data in target.Files)
        {
            string name = FileName(data);
            if (s_devices.Contains(name.Split('.')[0]))
            {
                yield return $"'{name}' is the name of a device of the DOS's, whatever its extension; give its file a 'name'";
            }
            else if (!FileNamePattern().IsMatch(name))
            {
                yield return $"'{name}' is not a name the SDK puts on a DOS disk, 1 to 8 capital letters, digits, '_' and '-', then an extension of up to 3; give its file a 'name'";
            }
            else if (!used.Add(name))
            {
                yield return $"{name} is on its DOS disk already; give its file another 'name'";
            }

            if (data.Address is not null)
            {
                yield return $"{name} goes on the DOS's disk as a file, which keeps no load address, so it cannot give 'address'";
            }
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The launch puts its own disk in drive A, so a target cannot give <c>disks</c>; and it fails, naming the DOS's
    ///   disk, when the build found none.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        string where = $"{target.Project.File}: target {target.Name}";
        if (launch.ContainsKey("disks"))
        {
            throw new ProjectException(
                $"{where}: an msdos target boots its own disk in drive A, so its options and its launch cannot give 'disks'.");
        }

        if (target.BuildsImage && Find(target) is null)
        {
            throw new ProjectException($"{where}: it boots its DOS disk, but {Missing(target)}.");
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string name = ProgramName(target);
        byte[] program = Command(build);
        string file = Beside(build, ".com");
        File.WriteAllBytes(file, program);
        const string Kind = "DOS command (.COM)";
        string note = $"put it on a DOS disk as {name}.COM, and type {name} at the prompt";
        if (!target.BuildsImage) { return new(file, Kind, Image: null, ImageKind: null, note); }
        if (Find(target) is not { } system)
        {
            return new(file, Kind, Image: null, ImageKind: null, note, Missing(target));
        }

        List<(string Name, byte[] Contents)> files =
        [
            ($"{name}.COM", program),
            .. target.Files.Select(data => (FileName(data), File.ReadAllBytes(data.Path))),
            (StartFile, Encoding.ASCII.GetBytes($"{name}\r\n"))
        ];

        byte[] disk;
        try
        {
            disk = DosBootDisk.Make(File.ReadAllBytes(system), files);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or IOException)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: on the DOS's disk: {exception.Message}");
        }

        string image = Beside(build, ".img");
        File.WriteAllBytes(image, disk);
        return new(file, Kind, image, "DOS disk", $"boot the disk in drive A, which runs {name}");
    }

    /// <summary>
    ///  Gets the name of a target's program on its disk: its project's name in capitals, its letters and digits, cut to
    ///  eight.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(char.IsAsciiLetterOrDigit)]);
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    // The program as the DOS loads it, checked to load at $0100 and to start at its entry or with a JMP to it.
    private static byte[] Command(TargetBuild build)
    {
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        string where = $"{build.Target.Project.File}: target {build.Target.Name}";
        if (start != LoadAddress)
        {
            throw new ProjectException(
                $"{where}: the DOS loads a .COM program at ${LoadAddress:X4}, but the program starts at ${start:X4}; place it at ${LoadAddress:X4}.");
        }

        // JMP with a displacement of a word or of a byte, from the instruction after it.
        int? jump = bytes switch
        {
            [0xE9, var low, var high, ..] => (ushort)(start + 3 + (low | (high << 8))),
            [0xEB, var near, ..] => (ushort)(start + 2 + (sbyte)near),
            _ => null
        };

        return build.Entry == start || build.Entry == jump
            ? bytes
            : throw new ProjectException(
                $"{where}: the DOS starts a .COM program at its first byte, ${start:X4}, but its entry is ${build.Entry:X4}; put the entry first, or a JMP to it in STARTUP.");
    }

    // A file's name on the disk: its 'name', or its file name in capitals.
    private static string FileName(TargetFile data) => data.Name ?? Path.GetFileName(data.Path).ToUpperInvariant();

    // The machine's DOS disk, the first of its sets found by its hash, or null.
    private static string? Find(ProjectTarget target)
    {
        foreach (string id in s_sets.GetValueOrDefault(target.Machine.Id, []))
        {
            BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, id);
            if (BootMedia.Find(set, BootMedia.Roots(set, target.BootImage))?.Values.Single() is { } found)
            {
                return found;
            }
        }

        return null;
    }

    // What the build needs and did not find: the machine's first DOS disk, and any it would take instead.
    private static string Missing(ProjectTarget target)
    {
        string[] ids = s_sets[target.Machine.Id];
        BootMediaSet first = BootMedia.Named(SdkModules.SdkDirectory, ids[0]);
        string missing = BootMedia.Missing(first, BootMedia.Roots(first, target.BootImage));
        return ids.Length == 1
            ? missing
            : $"{missing}; or instead, {string.Join(", or ", ids.Skip(1).Select(id => BootMedia.Named(SdkModules.SdkDirectory, id).Title))}";
    }

    [GeneratedRegex(@"^[A-Z0-9_-]{1,8}(\.[A-Z0-9_-]{1,3})?$")]
    private static partial Regex FileNamePattern();
}
