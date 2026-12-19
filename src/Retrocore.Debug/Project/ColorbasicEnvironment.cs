// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>colorbasic</c> environment: a Color Computer program on a cassette, which Color BASIC's <c>CLOADM</c> loads
///  and <c>EXEC</c> starts.
/// </summary>
/// <remarks>
///  <para>
///   The tape, <c>&lt;name&gt;.cas</c>, is one machine-language file (<see cref="CocoTape"/>): the program's bytes from
///   its load address, under the project's name in capitals cut to eight, with its entry as the address <c>EXEC</c>
///   starts. A launch puts it in the cassette recorder, waits for BASIC's <c>OK</c>, types <c>CLOADM"&lt;NAME&gt;"</c>,
///   and once the program has loaded and the tape has stopped, <c>EXEC</c>, which jumps to its entry; the program goes
///   back to BASIC with <c>RTS</c>. <c>"image": false</c> leaves the tape out, and the binary holds the bytes from the
///   load address.
///  </para>
///  <para>
///   BASIC sources (<c>"kind": "basic"</c>) go on the tape as Extended Color BASIC, or the CoCo 3's Super Extended
///   Color BASIC, crunched as <c>CSAVE</c> writes it, each under its file's name up to its first dot, in capitals, its
///   letters and digits from a letter, cut to eight, which must differ between them and from the program's; the
///   project's <c>entry</c> must then be one of them, first on the tape, then the program, then the other BASIC
///   sources. A launch types <c>CLOAD"&lt;NAME&gt;"</c> at BASIC's <c>OK</c> and, once the program is in, <c>RUN</c>;
///   the BASIC program loads the routines with <c>CLOADM</c>, the next file on the tape, and calls them with
///   <c>EXEC</c>. BASIC's program starts at <c>$1E01</c>, and its variables right after it, so the routines must load
///   at least 256 bytes above the end of the longest, room for about 36 numbers or strings; BASIC's strings and stack
///   are at the top of RAM.
///  </para>
/// </remarks>
internal sealed class ColorbasicEnvironment : TargetEnvironment
{
    /// <inheritdoc/>
    internal override string Name => "colorbasic";

    /// <inheritdoc/>
    internal override bool TakesBasic => true;

    /// <inheritdoc/>
    internal override string BasicProgramName(string path) => BasicName(path);

    /// <inheritdoc/>
    internal override BasicDialect? BasicDialectOf(ProjectTarget target) => Dialect(target, disk: 0);

    /// <inheritdoc/>
    internal override string NoFiles => "the 'colorbasic' environment puts only its program and basic sources on its tape, so it takes no 'files'";

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays at 1500 baud, about 180 bytes a second of the machine's time (a fast cassette only runs the
    ///   host faster), so even 32K plays in about three of the machine's minutes; a launch that has not started the
    ///   program in ten has failed, such as at an I/O error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 600;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".cas"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The launch puts the tape in itself and boots BASIC from the machine's ROMs, so a target cannot give a cassette,
    ///   a cartridge, disks or a disk controller, which would start Disk BASIC: that is the <c>diskbasic</c>
    ///   environment. Nor can it give a Multi-Pak, which holds ROM packs and the disk controller; <c>rs232Pak</c> fits
    ///   the RS-232 Pak alone. Nor can a CoCo 1 or 2 target leave out Extended BASIC, whose graphics pages and
    ///   program the maps place it above.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        // The maps place the program above Extended BASIC's graphics pages and program, which Color BASIC alone, on a
        // CoCo 1 or 2 without Extended BASIC, puts elsewhere; the CoCo 3's one ROM always has it.
        if (target.Machine.Id != "coco3" && launch.String("extendedBasic") is "none")
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: a colorbasic target runs under Extended Color BASIC, whose memory its maps give, so its options and its launch cannot give 'extendedBasic' none.");
        }

        foreach (string option in (string[])["cassette", "cartridge", "disks", "diskController", "multiPak"])
        {
            if (launch.ContainsKey(option))
            {
                string why = option switch
                {
                    "cassette" or "cartridge" => "loads its own tape with CLOADM under Color BASIC",
                    "multiPak" => "keeps ROM packs and the disk controller out of its cartridge port (rs232Pak fits the RS-232 Pak alone)",
                    _ => "boots Color BASIC with no disk controller, as Disk BASIC is the diskbasic environment"
                };

                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a colorbasic target {why}, so its options and its launch cannot give '{option}'.");
            }
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        string name = ProgramName(build.Target);
        if (!build.Target.BuildsImage)
        {
            return new(File: null, FileKind: null, Image: null, ImageKind: null, "the binary is the program's bytes from its load address");
        }

        (int start, byte[] bytes) = ProjectBuild.Image(build);
        string tape = Beside(build, ".cas");
        byte[] program = CocoTape.Write(name, start, bytes, build.Entry);
        if (build.Target.BasicEntry is not { } entry)
        {
            File.WriteAllBytes(tape, program);
            return new(File: null, FileKind: null, tape, "Color Computer tape (CAS)", $"CLOADM\"{name}\", then EXEC once it has loaded");
        }

        // The entry first, which the launch CLOADs, then the program, which the entry CLOADMs, then the others.
        List<string> others = build.Target.BasicFiles();
        others.Remove(entry);
        List<byte> files = [.. BasicFile(build, entry), .. program];
        foreach (string source in others) { files.AddRange(BasicFile(build, source)); }
        File.WriteAllBytes(tape, [.. files]);
        return new(File: null, FileKind: null, tape, "Color Computer tape (CAS)", $"CLOAD\"{BasicName(entry)}\", then RUN, which loads {name} with CLOADM");
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC sources need a BASIC entry, as the program then starts from BASIC, and names, from a letter, that differ
    ///   from each other's and the program's, which <c>CLOAD</c> and <c>CLOADM</c> find them by.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        List<string> sources = target.BasicFiles();
        if (sources.Count == 0) { yield break; }
        if (!target.BuildsImage)
        {
            yield return "its basic sources go on its tape, which \"image\": false leaves out";
        }

        if (target.BasicEntry is null)
        {
            yield return "with basic sources, the project's 'entry' must be one of them, which a launch CLOADs and RUNs";
        }

        foreach (string problem in BasicNameProblems(sources, "on the tape", ProgramName(target)))
        {
            yield return problem;
        }
    }

    /// <summary>
    ///  Gets where BASIC's program starts under Color BASIC with Extended BASIC, above its four graphics pages.
    /// </summary>
    internal const int BasicStart = 0x1E01;

    /// <summary>
    ///  The bytes a BASIC program's variables are given between its end, where CLOAD and LOAD set <c>VARTAB</c>, and the
    ///  routines it loads: seven a number or string, so about 36 of them, besides its arrays.
    /// </summary>
    internal const int VariableRoom = 256;

    /// <summary>
    ///  Gets the name a BASIC source's program has on a Color Computer's tape or disk: its file's name up to its first
    ///  dot, in capitals, its letters and digits from a letter, cut to eight.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name, empty when none of the file's name is left.</returns>
    internal static string BasicName(string path) => Shorten(BasicSources.Stem(path));

    /// <summary>
    ///  Gets the Color Computer's BASIC a target's sources are crunched as: Extended Color BASIC, or the CoCo 3's
    ///  Super Extended Color BASIC, with Disk BASIC's words when it is fitted.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="disk">
    ///  Disk BASIC's version, 10 for 1.0 or 11 for 1.1, or 0 without it, as <see cref="BasicDialect.ColorBasicWith"/>
    ///  takes it.
    /// </param>
    /// <returns>The dialect.</returns>
    internal static BasicDialect Dialect(ProjectTarget target, int disk) => target.Machine.Id == "coco3"
        ? BasicDialect.SuperExtendedColorBasicWith(disk)
        : BasicDialect.ColorBasicWith(extended: true, disk);

    /// <summary>
    ///  Gets a BASIC source's program, crunched as a target's machine crunches it, as it is in memory from where BASIC's
    ///  program starts, checking that the program loads above it.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <param name="path">The source's full path.</param>
    /// <param name="basicStart">Where BASIC's program starts.</param>
    /// <param name="disk">Disk BASIC's version, as <see cref="Dialect"/> takes it.</param>
    /// <returns>The program's bytes, from its first line's link to the zero link after its last.</returns>
    /// <exception cref="ProjectException">
    ///  The source names another dialect, has errors, or leaves less than <see cref="VariableRoom"/> bytes between its
    ///  end and where the program loads.
    /// </exception>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be read.</exception>
    internal static byte[] BasicImage(TargetBuild build, string path, int basicStart, int disk)
    {
        ProjectTarget target = build.Target;
        byte[] image = BasicSources.Read(target, path, Dialect(target, disk)).ToImage(address: basicStart);
        (int start, _) = ProjectBuild.Image(build);
        int end = basicStart + image.Length;
        if (start < end + VariableRoom)
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: the program loads at ${start:X4}, but BASIC keeps {BasicName(path)} from ${basicStart:X4} to ${end - 1:X4}, and its variables from there up; give the target's memoryMap a load of ${end + VariableRoom:X4} or above, which leaves them {VariableRoom} bytes.");
        }

        return image;
    }

    /// <summary>
    ///  Gets the problems with BASIC sources' names: one with no letter, and two the same, or the same as another
    ///  file's.
    /// </summary>
    /// <param name="sources">The sources' paths.</param>
    /// <param name="where">Where the programs go, such as <c>on the tape</c>.</param>
    /// <param name="taken">A name another file there has, or <see langword="null"/>.</param>
    /// <returns>The problems.</returns>
    internal static IEnumerable<string> BasicNameProblems(List<string> sources, string where, string? taken)
    {
        HashSet<string> names = [with(StringComparer.Ordinal)];
        if (taken is not null) { names.Add(taken); }
        foreach (string source in sources)
        {
            string name = BasicName(source);
            if (name.Length == 0)
            {
                yield return $"the basic source {source} has no letter in its name before its first dot, which its program {where} is named by";
            }
            else if (!names.Add(name))
            {
                yield return name == taken
                    ? $"the basic source {source} is named {name} {where}, as the program is; rename its file"
                    : $"two basic sources are named {name} {where}, one of them {source}";
            }
        }
    }

    // A BASIC source's file on the tape, as CSAVE writes it.
    private static byte[] BasicFile(TargetBuild build, string path) =>
        CocoTape.WriteBasic(BasicName(path), BasicImage(build, path, BasicStart, disk: 0));

    /// <summary>
    ///  Gets the name of a target's program on its tape: its project's name in capitals, its letters and digits from a
    ///  letter, cut to eight.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = Shorten(target.Project.Name);
        return name.Length == 0 ? "PROGRAM" : name;
    }

    // A name in capitals, its letters and digits from a letter, cut to eight.
    private static string Shorten(string text)
    {
        string name = new([.. text.ToUpperInvariant().Where(char.IsAsciiLetterOrDigit)]);
        name = name.TrimStart('0', '1', '2', '3', '4', '5', '6', '7', '8', '9');
        return name[..Math.Min(name.Length, CocoTape.NameLength)];
    }
}
