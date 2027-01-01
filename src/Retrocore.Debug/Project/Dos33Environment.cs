// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>dos33</c> environment: an Apple II program as a B file on a DOS 3.3 disk, whose <c>HELLO</c> starts it
///  as the disk boots.
/// </summary>
/// <remarks>
///  <para>
///   The disk, <c>&lt;name&gt;.dsk</c> in DOS 3.3's sector order, holds DOS 3.3 (1983) as <c>INIT</c> writes it on a
///   48K machine, built from the SDK's sources, or the DOS of the user's own System Master where there is no source or
///   the target names a <c>bootImage</c>; <c>HELLO</c>, in the machine's BASIC; the program, a B file at its load
///   address named for the project in capitals; and the target's <c>files</c>, each a B file at its <c>address</c>, or
///   <c>$0000</c> when it gives none, for a program to <c>BLOAD</c> with <c>,A</c>. <c>HELLO</c> <c>BRUN</c>s the
///   program when its entry is its first byte, and otherwise <c>BLOAD</c>s it and <c>CALL</c>s its entry.
///   <c>"image": false</c> leaves the disk out, and the binary holds what the B file would, the bytes from its load
///   address. A launch boots the disk.
///  </para>
///  <para>
///   A BASIC source (<c>"kind": "basic"</c>) goes on the disk as a program in the machine's BASIC, Applesoft (an A
///   file) or, on the Apple II, Integer BASIC (an I file), named as its file is up to its first dot, in capitals, its
///   letters and digits: <c>menu.applesoft.bas</c> is <c>MENU</c>. A source in another dialect, by its extension or
///   pragma, fails the build, as does one with errors, naming each; its warnings do not. When the project's
///   <c>entry</c> is a BASIC source, <c>HELLO</c> <c>RUN</c>s it instead of starting the program, which the BASIC
///   program loads itself, such as with <c>PRINT CHR$(4);"BLOAD NAME"</c>. BASIC sources need the disk, so a target
///   with them cannot give <c>"image": false</c>.
///  </para>
/// </remarks>
internal sealed class Dos33Environment : TargetEnvironment
{
    // The options whose disks the Apple IIc Plus would start before a 5.25-inch one.
    private static readonly string[] s_plusDisks = ["disk35Images", "uniDisks", "uniDiskImages"];

    /// <summary>
    ///  The most characters a DOS 3.3 file name has.
    /// </summary>
    internal const int NameLength = 30;

    /// <inheritdoc/>
    internal override string Name => "dos33";

    /// <inheritdoc/>
    internal override bool TakesFiles => true;

    /// <inheritdoc/>
    internal override bool TakesBasic => true;

    /// <inheritdoc/>
    internal override string BasicProgramName(string path) => BasicName(path);

    /// <inheritdoc/>
    internal override BasicDialect? BasicDialectOf(ProjectTarget target) => BasicSources.AppleDialect(target);

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   DOS boots and HELLO starts the program in a few of the machine's seconds; a launch that has not started it in
    ///   30 has failed, such as at a DOS error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 30;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".dsk"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The disk goes in slot 6's Disk II, the SDK's firmware's, the Apple IIc's built-in drive or the first on a IIc Plus's
    ///   connector, and the machine boots it as it powers on. The Apple II does that with the Autostart ROM, which the launch gives it: its original
    ///   Monitor stops at its prompt.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        if (target.Machine.Id == "apple2-ii")
        {
            if (launch.String("monitor") is "original")
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a dos33 target boots its disk as the machine powers on, which the Apple II's original Monitor does not do; leave out 'monitor', or give 'autostart'.");
            }

            launch["monitor"] = "autostart";
        }

        FitBootDrive(target, launch);
        if (target.BuildsImage && !HasDos(target) && FindMaster(target) is null)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: it boots its DOS 3.3 disk, but {NoDos(target)}.");
        }
    }

    /// <inheritdoc/>
    internal override bool TakesBootImage => true;

    // The System Masters whose DOS a target's disk can have, by their ids in the boot media's catalog.
    private static readonly string[] s_masters = ["dos33-1983", "dos33-1980"];

    // Whether a target's disk has the DOS built from the SDK's source: sdk/RomSources.props can leave the source out, and a
    // target that names a bootImage has the DOS of the disk there.
    private static bool HasDos(ProjectTarget target) =>
        target.BootImage is null && SdkFiles.Exists(SdkModules.DosPath("Dos33.asm"));

    private static string? FindMaster(ProjectTarget target) =>
        BootMedia.FindFirst(SdkModules.SdkDirectory, s_masters, target.BootImage);

    private static string NoDos(ProjectTarget target) =>
        BootMedia.MissingFirst(SdkModules.SdkDirectory, s_masters, target.BootImage);

    // DOS for a target's disk, its tracks 0 to 2: built from the SDK's source as INIT writes it, or a System Master's own,
    // which moves itself to the top of memory as it boots and then runs the same.
    private static byte[]? DosTracks(ProjectTarget target) => HasDos(target)
        ? DosDisk.Dos33Tracks(SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm"), master: false).Sections[0].Bytes.Span)
        : FindMaster(target) is { } master ? File.ReadAllBytes(master)[..DosTracksSize] : null;

    // Tracks 0 to 2's bytes, 16 sectors each.
    private const int DosTracksSize = 3 * 16 * 256;

    /// <summary>
    ///  Has an Apple II's launch fit the drive that a target's own disk boots from: slot 6's Disk II, or a drive
    ///  that is always there, the Apple IIc's built-in one or the IIc Plus's first 5.25-inch one.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="launch">The launch: the target's options and the launch configuration's own attributes.</param>
    /// <exception cref="ProjectException">The launch gives an option that chooses the drive or its disk.</exception>
    internal static void FitBootDrive(ProjectTarget target, JsonObject launch)
    {
        (string drive, bool isOnPort) = target.Machine.Id switch
        {
            "apple2-iic" => ("the built-in drive", true),
            "apple2-iic-plus" => ("the first 5.25-inch drive, after empty 3.5-inch ones", true),
            _ => ("slot 6's 16-sector Disk II", false)
        };

        string[] options =
        [
            "diskImage", "disks", "diskController", "diskBootRom", "diskSequencerRom", "sequencerLayout", "diskSectors",
            .. target.Machine.Id == "apple2-iic-plus" ? s_plusDisks : []
        ];

        foreach (string option in options)
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a {target.Environment} target boots its own disk in {drive}, so its "
                        + $"options and its launch cannot give '{option}'.");
            }
        }

        if (!isOnPort) { launch["diskController"] = "diskII"; }
    }

    /// <inheritdoc/>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        if (target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of a DOS 3.3 System Master";
        }

        if (!target.BuildsImage && target.BasicFiles().Count != 0)
        {
            yield return "its basic sources go on its disk, which \"image\": false leaves out";
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        string program = ProgramName(build.Target);
        if (!build.Target.BuildsImage)
        {
            return new(File: null, FileKind: null, Image: null, ImageKind: null, $"the binary is the B file {program}, which loads at its first address");
        }

        if (DosTracks(build.Target) is not { } dos)
        {
            // The BASIC sources are still read, so that their errors as BASIC fail the build.
            BasicDialect dialect = BasicSources.AppleDialect(build.Target);
            foreach (string source in build.Target.BasicFiles()) { BasicSources.Read(build.Target, source, dialect); }
            return new(
                File: null,
                FileKind: null,
                Image: null,
                ImageKind: null,
                $"the binary is the B file {program}, which loads at its first address",
                NoDos(build.Target));
        }

        string disk = Beside(build, ".dsk");
        File.WriteAllBytes(disk, Disk(build, dos));
        string started = build.Target.BasicEntry is { } entry ? BasicName(entry) : program;
        return new(File: null, FileKind: null, disk, "DOS 3.3 disk", $"boot the disk, and HELLO starts {started}");
    }

    /// <summary>
    ///  Builds a target's DOS 3.3 disk.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <param name="dos">DOS, the disk's tracks 0 to 2 in DOS 3.3's sector order.</param>
    /// <returns>The disk's 143,360 bytes, in DOS 3.3's sector order.</returns>
    /// <exception cref="ProjectException">
    ///  A file's name is not a DOS 3.3 name, two files share a name, or the files do not fit on the disk.
    /// </exception>
    /// <exception cref="IOException">A file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read.</exception>
    internal static byte[] Disk(TargetBuild build, ReadOnlySpan<byte> dos)
    {
        ProjectTarget target = build.Target;
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        string program = ProgramName(target);
        if (program == "HELLO")
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: the program would be HELLO on the disk, the name of the program that starts it; give the project another 'name'.");
        }

        // HELLO is in the machine's own BASIC: Integer BASIC on the Apple II, which has no CHR$, so its Ctrl-D is in
        // the string, as the escape {$84}; the enhanced IIe's AppleSoft, which takes lowercase keywords, or the
        // original's.
        BasicDialect dialect = BasicSources.AppleDialect(target);
        bool integer = dialect == BasicDialect.Integer;
        string command = build.Entry == start ? $"BRUN {program}" : $"BLOAD {program}";
        // Integer BASIC's numbers run from -32767 to 32767, so CALL takes an address from $8000 as a negative one, and
        // $8000 itself as the sum Integer BASIC makes of -32767 and -1.
        string address = !integer || build.Entry <= short.MaxValue
            ? $"{build.Entry}"
            : build.Entry == 0x8000 ? "-32767-1" : $"{build.Entry - 0x10000}";

        string call = build.Entry == start ? "" : $":CALL {address}";
        string? basicEntry = target.BasicEntry;
        if (basicEntry is not null)
        {
            (command, call) = ($"RUN {BasicName(basicEntry)}", "");
        }

        string text = integer
            ? $"10 PRINT \"{{$84}}{command}\"{call}\n"
            : $"10 PRINT CHR$(4);\"{command}\"{call}\n";

        BasicProgram hello = BasicProgram.Parse(text, dialect).Program
            ?? throw new ProjectException($"{target.Project.File}: target {target.Name}: the greeting program does not parse.");

        List<DosFile> files =
        [
            integer ? DosFile.IntegerBasic("HELLO", hello.ToImage()) : DosFile.AppleSoft("HELLO", hello.ToImage(address: 0x0801)),
            DosFile.Binary(program, start, bytes)
        ];

        HashSet<string> names = [with(StringComparer.Ordinal), "HELLO", program];
        foreach (string source in target.BasicFiles())
        {
            string name = BasicName(source);
            if (!names.Add(name))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: two files on the disk are named {name}, one of them {source}; rename the BASIC source.");
            }

            BasicProgram basic = BasicSources.Read(target, source, dialect);
            files.Add(integer ? DosFile.IntegerBasic(name, basic.ToImage()) : DosFile.AppleSoft(name, basic.ToImage(address: 0x0801)));
        }

        foreach (TargetFile file in target.Files)
        {
            string name = file.Name ?? Path.GetFileName(file.Path).ToUpperInvariant();
            if (!IsName(name))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: '{name}' is not a DOS 3.3 file name, 1 to {NameLength} characters from a capital letter with no comma; give its file a 'name'.");
            }

            if (!names.Add(name))
            {
                throw new ProjectException($"{target.Project.File}: target {target.Name}: two files on the disk are named {name}.");
            }

            files.Add(DosFile.Binary(name, file.Address ?? 0, File.ReadAllBytes(file.Path)));
        }

        try
        {
            return DosDisk.Create(dos, files);
        }
        catch (ArgumentException exception)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: its files do not fit on a DOS 3.3 disk: {exception.Message}");
        }
    }

    /// <summary>
    ///  Gets the name of a target's program on its disk: its project's name in capitals, its letters, digits and dots.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when that does not start with a letter.</returns>
    internal static string ProgramName(ProjectTarget target) => ProgramName(target.Project.Name);

    /// <summary>
    ///  Gets the name a project's program has on its targets' disks: its name in capitals, its letters, digits and dots.
    /// </summary>
    /// <param name="projectName">The project's name.</param>
    /// <returns>The name, or <c>PROGRAM</c> when that does not start with a letter.</returns>
    internal static string ProgramName(string projectName)
    {
        string name = new([.. projectName.ToUpperInvariant().Where(character => character is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '.')]);
        return name.Length == 0 || !char.IsAsciiLetter(name[0]) ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    /// <summary>
    ///  Gets the name a BASIC source has on the disk: its file's name up to its first dot, in capitals, its letters and
    ///  digits, cut to 30.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name, or <c>PROGRAM</c> when that does not start with a letter.</returns>
    internal static string BasicName(string path)
    {
        return ProgramName(BasicSources.Stem(path));
    }

    // A DOS 3.3 file name: 1 to 30 printable characters from a capital letter, with no comma, which ends a name in a
    // command.
    private static bool IsName(string name) =>
        name.Length is > 0 and <= NameLength
            && char.IsAsciiLetterUpper(name[0])
            && name.All(character => character is >= ' ' and < '\u007F' and not ',');
}
