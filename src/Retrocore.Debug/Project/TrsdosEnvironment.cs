// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>trsdos</c> environment: a TRS-80 program as a <c>/CMD</c> load module, which the DOS loads and runs when its
///  name is typed at the DOS's prompt: LDOS 5.1.3 on the Model III, and TRSDOS 6 or LS-DOS 6.3 on the Model 4 and 4P.
/// </summary>
/// <remarks>
///  <para>
///   Its file, <c>&lt;name&gt;.cmd</c>, is the program as a load module (<see cref="LoadModule"/>): its bytes at their
///   address, from the map's load address (<c>$5200</c> under LDOS on the Model III, <c>$3000</c> under TRSDOS 6 on the
///   Model 4 and 4P), and its entry, where the DOS starts it. The DOSes are not SDK sources, so the disk,
///   <c>&lt;name&gt;.dmk</c>, is the machine's DOS disk, found by its hash (<see cref="BootMedia"/>), with the program
///   added as <c>&lt;NAME&gt;/CMD</c> and the target's <c>files</c> under their names (<see cref="LdosDisk"/>); the
///   Model 4's is the first found of TRSDOS 6.0's (as DMK, then IMD), 6.2's and LS-DOS 6.3's, which have 46K, 16K and
///   3K free; the 4P's the first found of TRSDOS 6.2's and LS-DOS 6.3's, as TRSDOS 6.0's does not boot on Retrocore's
///   4P (it does not show its date prompt within 20 seconds of the machine's time; no document the plans repository has
///   says whether a real 4P boots it). Without one the build fails naming it, as a launch does, or with
///   <c>--allow-missing-media</c> writes the program alone. A launch fits the disk controller, puts the disk in drive
///   0, gives the DOS its date and time, and at its prompt types the program's name. The Model I needs a DOS disk of
///   its own, which the SDK does not list yet, and TRSDOS 1.3's file system, on the Model III, is not written yet.
///  </para>
/// </remarks>
internal sealed class TrsdosEnvironment : TargetEnvironment
{
    /// <summary>
    ///  The boot media set the Model III's disk is built from.
    /// </summary>
    internal const string Model3System = "ldos513-model3";

    /// <summary>
    ///  The most characters a DOS file's name has, before its extension.
    /// </summary>
    internal const int NameLength = 8;

    // The boot media sets each machine's disk may be built from, the first found taken.
    private static readonly Dictionary<string, string[]> s_systems = new(StringComparer.Ordinal)
    {
        ["trs80-model3"] = [Model3System],
        ["trs80-model4"] = ["trsdos60-model4", "trsdos60-model4-imd", "trsdos62-model4", "lsdos63-model4"],

        // TRSDOS 6.0's disk does not show its date prompt within 20 seconds of the machine's time on Retrocore's 4P, as
        // the other DOSes' do (Trs80Model3RomTests.Model4PDoesNotBootTrsdos60). No document the plans repository has
        // says whether a real 4P boots it.
        ["trs80-model4p"] = ["trsdos62-model4", "lsdos63-model4"]
    };

    // The DOSes' library commands, which they run before they look for a file of the name.
    private static readonly HashSet<string> s_library =
    [
        with(StringComparer.Ordinal),
        "APPEND", "ATTRIB", "AUTO", "BOOT", "BUILD", "CAT", "CLOCK", "CLS", "COPY", "CREATE", "DATE", "DEBUG", "DEVICE",
        "DIR", "DO", "DUMP", "FILTER", "FORMS", "FREE", "KILL", "LIB", "LINK", "LIST", "LOAD", "MEMORY", "PROT",
        "PURGE", "REMOVE", "RENAME", "RESET", "ROUTE", "RUN", "SET", "SETCOM", "SETKI", "SPOOL", "SYSGEN", "SYSTEM", "TIME",
        "TOF", "VERIFY"
    ];

    /// <inheritdoc/>
    internal override string Name => "trsdos";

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
    internal override bool BuildsFor(CatalogMachine machine) => s_systems.ContainsKey(machine.Id);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The DOS boots and asks for the date in about 15 of the machine's seconds, and loads the program in a few more;
    ///   a launch that has not started it in 60 has failed, such as at a disk error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 60;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".cmd", ".dmk"];

    /// <inheritdoc/>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        if (!BuildsFor(target.Machine))
        {
            yield return $"the 'trsdos' environment builds only for the Model III, the Model 4 and the 4P yet, whose DOS disks the SDK lists; {target.Machine.Id} needs one of its own";
        }

        // The DOS runs its own commands of these names rather than a file's.
        if (s_library.Contains(ProgramName(target)))
        {
            yield return $"its program would be {ProgramName(target)}/CMD, which the DOS's own {ProgramName(target)} command stands in for when its name is typed; give the project another 'name'";
        }

        if (target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of its DOS disk";
        }

        // A file on the DOS's disk has a name the SDK writes and keeps no load address, with the disk found or not.
        foreach (TargetFile data in target.Files)
        {
            string full = FullName(data);
            (string name, string extension) = Split(full);
            if (!LdosDisk.IsName(name, extension))
            {
                yield return $"'{full}' is not a name the SDK puts on a DOS disk, 1 to 8 capital letters and digits from a letter, then an extension of up to 3, also from a letter; give its file a 'name'";
            }

            if (data.Address is not null)
            {
                yield return $"{full} goes on the DOS's disk as a file, which keeps no load address, so it cannot give 'address'";
            }
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The launch fits the disk controller, puts its own disk in drive 0 and types the program's name, so a target
    ///   cannot give <c>disks</c>, <c>diskController</c> or <c>command</c>; and it fails, naming the DOS disk, when the
    ///   build found none.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        string where = $"{target.Project.File}: target {target.Name}";
        foreach (string option in (string[])["disks", "diskController", "command"])
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{where}: a trsdos target boots its own disk in drive 0 and types its program's name, so its options and its launch cannot give '{option}'.");
            }
        }

        launch["diskController"] = true;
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
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        byte[] module = LoadModule.Write(start, bytes, build.Entry, name);
        string file = Beside(build, ".cmd");
        File.WriteAllBytes(file, module);
        if (!target.BuildsImage)
        {
            return new(file, "DOS load module (/CMD)", Image: null, ImageKind: null, $"put it on the DOS's disk as {name}/CMD, and type {name} at the DOS's prompt");
        }

        if (Find(target) is not { } system)
        {
            return new(file, "DOS load module (/CMD)", Image: null, ImageKind: null,
                $"put it on the DOS's disk as {name}/CMD, and type {name} at the DOS's prompt",
                Missing(target));
        }

        string where = $"{target.Project.File}: target {target.Name}";
        FloppyDisk disk = Trs80DiskImage.Read(File.ReadAllBytes(system), Path.GetExtension(system)).Disk;
        try
        {
            LdosDisk.Add(disk, name, "CMD", module);
            foreach (TargetFile data in target.Files)
            {
                (string fileName, string extension) = Split(FullName(data));
                LdosDisk.Add(disk, fileName, extension, File.ReadAllBytes(data.Path));
            }
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidOperationException)
        {
            throw new ProjectException($"{where}: on the DOS's disk: {exception.Message}");
        }

        string image = Beside(build, ".dmk");
        File.WriteAllBytes(image, DmkFormat.Write(disk));
        return new(file, "DOS load module (/CMD)", image, "TRS-80 DOS disk (DMK)", $"boot the disk in drive 0, and type {name} at the DOS's prompt");
    }

    /// <summary>
    ///  Gets the name of a target's program on its disk, which is typed to run it: its project's name in capitals, its
    ///  letters and digits from a letter, cut to eight.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(char.IsAsciiLetterOrDigit)]);
        name = name.TrimStart('0', '1', '2', '3', '4', '5', '6', '7', '8', '9');
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    // A file's name on the disk: its 'name', or its file name in capitals.
    private static string FullName(TargetFile data) => data.Name ?? Path.GetFileName(data.Path).ToUpperInvariant();

    // A file's name and extension: a DOS writes the extension after a slash, and a file's name has it after a dot.
    private static (string Name, string Extension) Split(string full)
    {
        int split = full.IndexOfAny(['/', '.']);
        return split < 0 ? (full, "") : (full[..split], full[(split + 1)..]);
    }

    // The machine's DOS disk, the first of its sets found by its hash, or null.
    private static string? Find(ProjectTarget target)
    {
        foreach (string id in s_systems.GetValueOrDefault(target.Machine.Id, []))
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
        string[] ids = s_systems[target.Machine.Id];
        BootMediaSet first = BootMedia.Named(SdkModules.SdkDirectory, ids[0]);
        string missing = BootMedia.Missing(first, BootMedia.Roots(first, target.BootImage));
        return ids.Length == 1
            ? missing
            : $"{missing}; or instead, {string.Join(", or ", ids.Skip(1).Select(id => BootMedia.Named(SdkModules.SdkDirectory, id).Title))}";
    }
}
