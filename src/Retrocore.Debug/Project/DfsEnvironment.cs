// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting.Project;
using Retrocore.Media.Acorn;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>dfs</c> environment: a BBC Micro program as a <c>*RUN</c> file on an Acorn DFS disk, whose <c>!BOOT</c> runs
///  it when SHIFT-BREAK boots the disk.
/// </summary>
/// <remarks>
///  <para>
///   The disk, <c>&lt;name&gt;.ssd</c>, one side of 80 tracks, holds the program as <c>$.&lt;NAME&gt;</c>, the project's name
///   in capitals cut to the DFS's seven characters, loading at its load address and running at its entry; the target's
///   <c>files</c>, each at its <c>address</c> or <c>&amp;0000</c>, for a program to load with OSFILE at an address of
///   its own; and <c>$.!BOOT</c>, <c>*RUN &lt;NAME&gt;</c>, with the disk's boot option set to <c>*EXEC</c> it. A file's
///   name is <c>D.NAME</c>, in directory <c>D</c>, or <c>NAME</c> in <c>$</c>. The same files go on a UEF tape,
///   <c>&lt;name&gt;.uef</c>, for the tape filing system, at 1200 baud, each named <c>D.NAME</c>, or <c>NAME</c> for
///   <c>$</c>. <c>"image": false</c> leaves both out. A launch
///   boots the disk, holding SHIFT as the machine powers on.
///  </para>
///  <para>
///   BASIC sources (<c>"kind": "basic"</c>) go on the disk and the tape as BBC BASIC, tokenized as <c>SAVE</c> writes
///   it, each as <c>$.&lt;NAME&gt;</c>, its file's name up to its first dot in capitals, the characters a DFS name
///   takes but <c>|</c>, cut to seven, which must differ from each other's, the program's and <c>!BOOT</c>; it loads
///   at PAGE, <c>&amp;1900</c>, and runs at <c>&amp;8023</c>, BASIC's start, as <c>SAVE</c> records them. The project's
///   <c>entry</c> must then be one of them, and <c>!BOOT</c> is <c>CHAIN "&lt;NAME&gt;"</c> instead, so the launch
///   stops at power-on and the disk boots as it runs. The BASIC program loads the routines with <c>*LOAD</c> and calls
///   them with <c>CALL</c>. Its variables start at its end, TOP, so the routines must load at least 256 bytes above
///   the end of the longest.
///  </para>
/// </remarks>
internal sealed class DfsEnvironment : TargetEnvironment
{
    // The most characters a DFS file name has, without its directory.
    private const int NameLength = 7;

    /// <inheritdoc/>
    internal override string Name => "dfs";

    /// <inheritdoc/>
    internal override bool TakesBasic => true;

    /// <inheritdoc/>
    internal override string BasicProgramName(string path) => BasicName(path);

    /// <inheritdoc/>
    internal override BasicDialect? BasicDialectOf(ProjectTarget target) => BasicDialect.BbcBasic;

    /// <summary>
    ///  Gets where a BASIC program starts under the DFS: PAGE, above the DFS's workspace.
    /// </summary>
    internal const int Page = 0x1900;

    /// <summary>
    ///  The bytes a BASIC program's variables are given between its end, TOP, where they start, and the routines it
    ///  loads.
    /// </summary>
    internal const int VariableRoom = 256;

    // A BASIC program's file's addresses, as SAVE records them: PAGE and BASIC's start, in the I/O processor's memory.
    private const uint BasicLoad = 0xFFFF0000 | Page;
    private const uint BasicExecution = 0xFFFF8023;

    /// <inheritdoc/>
    internal override bool TakesFiles => true;

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The MOS and the DFS start, and the DFS loads and runs the program, in a few of the machine's seconds; a launch
    ///   that has not started it in 30 has failed, such as at a filing system's error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 30;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".ssd", ".uef"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The disk goes in drive 0 of the disk interface, which the launch fits, and the machine boots it with SHIFT
    ///   held from power-on, as SHIFT-BREAK does.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        foreach (string option in (string[])["disks", "boot", "diskInterface"])
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a dfs target boots its own disk in drive 0, so its options and its launch cannot give '{option}'.");
            }
        }

        launch["diskInterface"] = true;
        launch["boot"] = true;
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        string program = ProgramName(build.Target);
        if (!build.Target.BuildsImage)
        {
            return new(File: null, FileKind: null, Image: null, ImageKind: null, $"the binary is the *RUN file {program}, from its load address");
        }

        (List<AcornDfsFile> files, AcornDfsDisk disk) = Disk(build);
        string ssd = Beside(build, ".ssd");
        File.WriteAllBytes(ssd, disk.ToImage());
        string uef = Beside(build, ".uef");
        File.WriteAllBytes(uef, AcornTapeBuilder.BuildUef(TapeFiles(files)));
        return new(uef, "UEF tape, for *TAPE and *RUN", ssd, "DFS disk", build.Target.BasicEntry is { } entry
            ? $"SHIFT-BREAK boots the disk, and !BOOT CHAINs {BasicName(entry)}, which loads {program} with *LOAD"
            : $"SHIFT-BREAK boots the disk, and !BOOT runs {program}");
    }

    /// <summary>
    ///  Builds a target's DFS disk.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>
    ///  The program and data files, as the disk holds them, and the disk with them and its <c>!BOOT</c>.
    /// </returns>
    /// <exception cref="ProjectException">
    ///  A file's name is not a DFS name, two files share a name, or the files do not fit on the disk; or a BASIC source
    ///  does not read as BBC BASIC, has a line too long for SAVE's format, or leaves its variables too little room.
    /// </exception>
    /// <exception cref="IOException">A file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read.</exception>
    internal static (List<AcornDfsFile> Files, AcornDfsDisk Disk) Disk(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string where = $"{target.Project.File}: target {target.Name}";
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        string program = ProgramName(target);
        List<AcornDfsFile> files = [new('$', program, (uint)start, (uint)build.Entry, bytes)];
        foreach (string source in target.BasicFiles())
        {
            byte[] image;
            try
            {
                image = BasicSources.Read(target, source, BasicDialect.BbcBasic).ToImage();
            }
            // SAVE's format gives a line a length byte, so a line longer than 255 bytes cannot be saved.
            catch (InvalidOperationException exception)
            {
                throw new ProjectException($"{where}: {source} cannot go on the disk as BBC BASIC saves it: {exception.Message}");
            }

            int end = Page + image.Length;
            if (start < end + VariableRoom)
            {
                throw new ProjectException(
                    $"{where}: the program loads at &{start:X4}, but BASIC keeps {BasicName(source)} from PAGE, &{Page:X4}, to &{end - 1:X4}, and its variables from there up; give the target's memoryMap a load of &{end + VariableRoom:X4} or above, which leaves them {VariableRoom} bytes.");
            }

            files.Add(new('$', BasicName(source), BasicLoad, BasicExecution, image));
        }

        foreach (TargetFile file in target.Files)
        {
            string given = file.Name ?? Path.GetFileNameWithoutExtension(file.Path).ToUpperInvariant();
            string name = given;
            char directory = '$';
            if (name.Length > 2 && name[1] == '.')
            {
                directory = name[0];
                name = name[2..];
            }

            if (name.Length is 0 or > NameLength || !name.All(AcornDfsFile.IsNameCharacter) || !AcornDfsFile.IsNameCharacter(directory))
            {
                throw new ProjectException(
                    $"{where}: '{given}' is not a DFS file name, D.NAME or NAME with 1 to {NameLength} printable characters, none a space or . : \" # *; give its file a 'name'.");
            }

            AcornDfsFile added = new(directory, name, (uint)(file.Address ?? 0), ExecutionAddress: 0, File.ReadAllBytes(file.Path));

            // The DFS compares names and directories without case.
            bool Same(AcornDfsFile known) => char.ToUpperInvariant(known.Directory) == char.ToUpperInvariant(added.Directory)
                && string.Equals(known.Name, added.Name, StringComparison.OrdinalIgnoreCase);

            if (files.Any(Same) || (added.Directory == '$' && string.Equals(added.Name, AcornDfsDisk.BootFileName, StringComparison.OrdinalIgnoreCase)))
            {
                throw new ProjectException($"{where}: two files on the disk are named {char.ToUpperInvariant(added.Directory)}.{added.Name.ToUpperInvariant()}.");
            }

            files.Add(added);
        }

        AcornDfsDisk disk = AcornDfsDisk.Create(tracks: 80);
        disk.Title = Title(target);
        try
        {
            disk.AddRange(files);
            disk.AddBootFile(target.BasicEntry is { } entry ? $"CHAIN \"{BasicName(entry)}\"" : $"*RUN {program}");
        }
        catch (Exception exception) when (exception is InvalidOperationException or ArgumentException)
        {
            // A full catalogue or disk, or a file too long or at an address the catalogue cannot record.
            throw new ProjectException($"{where}: its files do not fit on a DFS disk: {exception.Message}");
        }

        return (files, disk);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC sources need a BASIC entry, which <c>!BOOT</c> CHAINs, and names that differ from each other's, the
    ///   program's and <c>!BOOT</c>.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        List<string> sources = target.BasicFiles();
        if (sources.Count == 0) { yield break; }
        if (!target.BuildsImage)
        {
            yield return "its basic sources go on its disk and tape, which \"image\": false leaves out";
        }

        if (target.BasicEntry is null)
        {
            yield return "with basic sources, the project's 'entry' must be one of them, which the disk's !BOOT CHAINs";
        }

        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase), ProgramName(target), AcornDfsDisk.BootFileName];
        foreach (string source in sources)
        {
            string name = BasicName(source);
            if (name.Length == 0)
            {
                yield return $"the basic source {source} has no character a DFS command can name before its first dot, which its program on the disk is named by";
            }
            else if (!names.Add(name))
            {
                yield return $"the basic source {source} is named $.{name} on the disk, as another file there is; rename its file";
            }
        }
    }

    /// <summary>
    ///  Gets the name a BASIC source's program has on the disk: its file's name up to its first dot, in capitals, the
    ///  characters a DFS name takes but <c>|</c>, cut to seven.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name, empty when none of the file's name is left.</returns>
    internal static string BasicName(string path)
    {
        string name = new([.. BasicSources.Stem(path).ToUpperInvariant().Where(IsCommandNameCharacter)]);
        return name[..Math.Min(name.Length, NameLength)];
    }

    /// <summary>
    ///  Gets the files a target's tape holds: the disk's, each named <c>D.NAME</c>, or the bare <c>NAME</c> for one in
    ///  <c>$</c>, so a program loads one under <c>*TAPE</c> by that name.
    /// </summary>
    /// <param name="files">The disk's files.</param>
    /// <returns>The tape's files.</returns>
    internal static IEnumerable<AcornTapeFile> TapeFiles(IEnumerable<AcornDfsFile> files) =>
        files.Select(file => new AcornTapeFile(
            file.Directory == '$' ? file.Name : $"{file.Directory}.{file.Name}", file.LoadAddress, file.ExecutionAddress, file.Data));

    /// <summary>
    ///  Gets the name of a target's program on its disk: its project's name in capitals, the characters a DFS name
    ///  takes but <c>|</c>, cut to seven.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(IsCommandNameCharacter)]);
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    // Whether a character goes in a name the SDK makes: one a DFS name takes, but not '.', which parts a directory from
    // a name, nor '|', which the DFS reads in a command as GSREAD's escape, so CHAIN, *RUN and *LOAD could not name it.
    private static bool IsCommandNameCharacter(char character) =>
        character is not '.' and not '|' && AcornDfsFile.IsNameCharacter(character);

    // The disk's title: the project's name in capitals, in the characters a title takes, cut to twelve.
    private static string Title(ProjectTarget target)
    {
        string title = new([.. target.Project.Name.ToUpperInvariant().Where(character => character is > ' ' and < '\u007F')]);
        return title[..Math.Min(title.Length, AcornDfsDisk.MaximumTitleLength)];
    }
}
