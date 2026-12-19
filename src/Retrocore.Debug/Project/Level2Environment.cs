// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting.Project;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>level2</c> environment: a TRS-80 Model I or Model III program on a Level II <c>SYSTEM</c> tape, which the
///  ROM's <c>SYSTEM</c> command loads and <c>/</c> starts.
/// </summary>
/// <remarks>
///  <para>
///   The tape, <c>&lt;name&gt;.cas</c>, is a 500 baud CAS image (<see cref="SystemTape"/>): the program's bytes from
///   its load address, in blocks of 256, under the project's name in capitals, cut to six, and its entry address. A
///   launch puts it in the cassette recorder, answers the ROM's start-up questions (the Model III's <c>Cass?</c> with
///   <c>L</c>, for 500 baud, and <c>MEMORY SIZE?</c> with Return), types <c>SYSTEM</c>, the tape's name, and once the
///   program has loaded, <c>/</c>, which jumps to its entry. <c>"image": false</c> leaves the tape out, and the binary
///   holds the bytes from the load address.
///  </para>
///  <para>
///   BASIC sources (<c>"kind": "basic"</c>) go on the tape after the program, each as Level II BASIC that
///   <c>CLOAD</c> reads, under its file's first letter, in capitals, which must differ between them; the project's
///   <c>entry</c> must then be one of them, first on the tape after the program. A launch answers <c>MEMORY SIZE?</c>
///   with the address below the program, so BASIC keeps its program, variables and strings under it, loads the
///   program with <c>SYSTEM</c>, as before, then at the <c>*?</c> prompt presses BREAK, back to BASIC, types
///   <c>CLOAD"&lt;letter&gt;"</c> and, once that program is in, <c>RUN</c>. The BASIC program calls the routines
///   through <c>USR</c>, with their address in <c>16526</c> and <c>16527</c>. The program must load above the
///   longest BASIC program, from <c>$42E9</c> on the Model I and <c>$43E9</c> on the Model III, with 53 bytes for
///   BASIC's strings and stack between, and no lower than
///   <c>$4417</c> and <c>$4517</c>, below which <c>MEMORY SIZE</c> leaves BASIC less than its ROM takes. On the Model III,
///   BREAK at <c>*?</c> restarts the machine (its <c>SYSTEM</c> jumps to <c>$06CC</c>, which returns through the
///   loader's fresh stack), so the launch answers its questions again; the program stays in memory.
///  </para>
/// </remarks>
internal sealed class Level2Environment : TargetEnvironment
{
    /// <inheritdoc/>
    internal override string Name => "level2";

    /// <inheritdoc/>
    internal override bool TakesBasic => true;

    /// <inheritdoc/>
    internal override string BasicProgramName(string path) => BasicName(path).ToString();

    /// <inheritdoc/>
    internal override BasicDialect? BasicDialectOf(ProjectTarget target) => BasicDialect.Level2;

    /// <inheritdoc/>
    internal override string NoFiles => "the 'level2' environment puts only its program and basic sources on its tape, so it takes no 'files'";

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays at 500 baud, about 60 bytes a second of the machine's time (a fast cassette only runs the
    ///   host faster), so the largest program a 48K machine holds, 47K, plays for about 800 of the machine's seconds;
    ///   a launch that has not started the program in twenty minutes of the machine's time has failed, such as at a tape
    ///   error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 1200;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".cas"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The launch puts the tape in itself, so a target cannot give <c>cassette</c>; and it boots with no disk, so the
    ///   ROM starts in BASIC rather than waiting for one.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        foreach (string option in (string[])["cassette", "disks", "diskController"])
        {
            if (launch.ContainsKey(option))
            {
                string why = option == "cassette"
                    ? "loads its own tape with SYSTEM"
                    : "boots with no disk controller, for the ROM to start in BASIC";

                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a level2 target {why}, so its options and its launch cannot give '{option}'.");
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
        File.WriteAllBytes(tape, [.. SystemTape.Write(name, start, bytes, build.Entry), .. BasicFiles(build)]);
        return new(File: null, FileKind: null, tape, "SYSTEM tape (CAS)", build.Target.BasicEntry is { } entry
            ? $"MEMORY SIZE {start - 1}, SYSTEM, then {name} at the *? prompt, then BREAK{(build.Target.Machine.Id == "trs80-model3" ? $", which restarts the Model III: Cass? and MEMORY SIZE {start - 1} again," : "")} and CLOAD\"{BasicName(entry)}\" and RUN"
            : $"SYSTEM, then {name} at the *? prompt, then / once it has loaded");
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC sources need a BASIC entry, as the program then starts from BASIC, and their names, a letter each, must
    ///   differ.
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

        HashSet<char> names = [];
        foreach (string source in sources)
        {
            if (!char.IsAsciiLetter(FirstCharacter(source)))
            {
                yield return $"the basic source {source} does not start with a letter, which CLOAD names it by";
            }
            else if (!names.Add(BasicName(source)))
            {
                yield return $"two basic sources are named {BasicName(source)} on the tape, one of them {source}; CLOAD names them by their first letter";
            }
        }
    }

    /// <summary>
    ///  Gets the name CLOAD gives a BASIC source's program: its file's first letter, in capitals.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The letter.</returns>
    internal static char BasicName(string path) => char.ToUpperInvariant(FirstCharacter(path));

    /// <summary>
    ///  Gets where BASIC's program starts on a target's machine: <c>$42E9</c> on the Model I, and <c>$43E9</c> on the
    ///  Model III, whose ROM keeps more below it.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The address.</returns>
    internal static int BasicStart(ProjectTarget target) => target.Machine.Id == "trs80-model3" ? 0x43E9 : 0x42E9;

    /// <summary>
    ///  Gets a BASIC source's program as Level II reads it.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="path">The source's full path.</param>
    /// <returns>The program.</returns>
    /// <exception cref="ProjectException">The source names another dialect, or has errors.</exception>
    /// <exception cref="IOException">The source cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The source cannot be read.</exception>
    internal static BasicProgram BasicProgram(ProjectTarget target, string path) =>
        BasicSources.Read(target, path, BasicDialect.Level2);

    // The tape's BASIC programs, the entry first, each as CSAVE writes it, checking that the program loads above them.
    private static byte[] BasicFiles(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        List<string> sources = target.BasicFiles();
        if (target.BasicEntry is { } entry)
        {
            sources.Remove(entry);
            sources.Insert(0, entry);
        }

        (int start, _) = ProjectBuild.Image(build);
        string where = $"{target.Project.File}: target {target.Name}";

        // MEMORY SIZE, answered with the address below the program, puts BASIC's top two below the answer, three below
        // the program, which the ROM refuses below its MINIMUM_MEMORY.
        int lowest = LowestBasicTop(target) + 3;
        if (sources.Count != 0 && start < lowest)
        {
            throw new ProjectException(
                $"{where}: the program loads at ${start:X4}, but MEMORY SIZE below it leaves BASIC less than the ${lowest - 3:X4} it needs; give the target's memoryMap a load of ${lowest:X4} or above, with room for BASIC's program and variables under it.");
        }

        List<byte> tape = [];
        foreach (string source in sources)
        {
            BasicProgram program = BasicProgram(target, source);
            // BASIC's top, three below the program, keeps 50 bytes of strings and its stack under it, so the
            // program goes no lower than that above the BASIC program; its variables need room besides.
            int end = BasicStart(target) + program.ToImage().Length;
            if (start < end + StringSpace + 3)
            {
                throw new ProjectException(
                    $"{where}: the program loads at ${start:X4}, but BASIC keeps {BasicName(source)} from ${BasicStart(target):X4} to ${end - 1:X4}, and its strings and stack {StringSpace + 3} bytes below the program; give the target's memoryMap a load of ${end + StringSpace + 3:X4} or above, with room for BASIC's variables.");
            }

            tape.AddRange(BasicTape.Write(program, BasicName(source)));
        }

        return [.. tape];
    }

    // The string space Level II's BASIC keeps below its top of memory until a CLEAR, with its stack below that.
    private const int StringSpace = 50;

    // The lowest top of memory Level II's BASIC takes, its ROM's MINIMUM_MEMORY: $4414 on the Model I, and $4514 on
    // the Model III, whose BASIC starts 256 bytes higher.
    private static int LowestBasicTop(ProjectTarget target) => BasicStart(target) + 0x12B;

    // A source's file name's first character.
    private static char FirstCharacter(string path) => Path.GetFileName(path) is { Length: > 0 } file ? file[0] : ' ';

    /// <summary>
    ///  Gets the name of a target's program on its tape: its project's name in capitals, its letters and digits from a
    ///  letter, cut to six.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROG</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(char.IsAsciiLetterOrDigit)]);
        name = name.TrimStart('0', '1', '2', '3', '4', '5', '6', '7', '8', '9');
        return name.Length == 0 ? "PROG" : name[..Math.Min(name.Length, SystemTape.NameLength)];
    }
}
