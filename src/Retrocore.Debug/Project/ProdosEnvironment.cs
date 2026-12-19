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
///  The <c>prodos</c> environment: an Apple II program as a ProDOS system file, <c>&lt;NAME&gt;.SYSTEM</c>, on a disk
///  with ProDOS 2.4.3, which ProDOS loads at <c>$2000</c> and starts at its first byte as the disk boots; or as a BIN
///  file that BASIC.SYSTEM's <c>STARTUP</c> runs.
/// </summary>
/// <remarks>
///  <para>
///   ProDOS is not an SDK source, so the disk is built from ProDOS 2.4.3's own disk, found by its hash (<see
///   cref="BootMedia"/>): its boot blocks and its <c>PRODOS</c> file, then, in the system form, the default, the
///   program as a SYS file (type <c>$FF</c>) loading at <c>$2000</c>, named for the project, and the target's
///   <c>files</c>, each a BIN file (type <c>$06</c>) whose aux type is its <c>address</c>, or 0, for a program to read
///   with the MLI's OPEN and READ. ProDOS runs the volume's first system file whose name ends <c>.SYSTEM</c>, the
///   program, as it starts, at <c>$2000</c>, so the program's entry is its first byte, or its first byte is a
///   <c>JMP</c>, as under SOS. The disk is <c>&lt;name&gt;.po</c>, in ProDOS's block order, and the binary is the
///   program's file's bytes. Without ProDOS 2.4.3 the build fails naming it, as a launch does, or with
///   <c>--allow-missing-media</c> writes the binary and leaves the disk out. <c>"image": false</c> leaves the disk out.
///   A launch boots the disk in slot 6, drive 1.
///  </para>
///  <para>
///   A target whose <c>image</c> gives <c>"boot": "basic"</c> is the BIN form instead: the disk has ProDOS's own
///   <c>BASIC.SYSTEM</c> as its system file, which runs the AppleSoft program <c>STARTUP</c> as it starts, and
///   <c>STARTUP</c> <c>BRUN</c>s the program, as DOS 3.3's <c>HELLO</c> does, or, where its entry is not its first
///   byte, <c>BLOAD</c>s it and <c>CALL</c>s its entry. The program is a BIN file whose aux type is its load address,
///   named for the project (cut to 15). Its map, <c>apple2-48k-basic</c>, leaves out what BASIC.SYSTEM and
///   <c>STARTUP</c> keep, and loads the program at <c>$2000</c>, above <c>STARTUP</c>, which goes on running once the
///   program returns.
///  </para>
///  <para>
///   The BIN form takes BASIC sources (<c>"kind": "basic"</c>) too: each goes on the disk as a BAS file, read as the
///   machine's AppleSoft and named for its file, up to its first dot, in capitals (cut to 15). Where the project's
///   <c>entry</c> is one of them, <c>STARTUP</c> <c>RUN</c>s it instead of starting the program, which the BASIC
///   program may <c>BLOAD</c> and <c>CALL</c>. The system form, which has no BASIC.SYSTEM, refuses them, as does
///   <c>"image": false</c>.
///  </para>
/// </remarks>
internal sealed class ProdosEnvironment : TargetEnvironment
{
    /// <summary>
    ///  The boot media set the disk is built from.
    /// </summary>
    internal const string BootSet = "prodos-2.4.3";

    /// <summary>
    ///  Where ProDOS loads a system file, and starts it.
    /// </summary>
    internal const int LoadAddress = 0x2000;

    /// <summary>
    ///  ProDOS's file type of a system file, which it runs as it starts: SYS.
    /// </summary>
    internal const int SystemType = 0xFF;

    /// <summary>
    ///  ProDOS's file type of a binary file, which the target's files are: BIN.
    /// </summary>
    internal const int BinaryType = 0x06;

    /// <summary>
    ///  ProDOS's file type of an AppleSoft program, which <c>STARTUP</c> is: BAS.
    /// </summary>
    internal const int AppleSoftType = 0xFC;

    /// <summary>
    ///  Where AppleSoft programs load, <c>STARTUP</c>'s aux type.
    /// </summary>
    internal const int AppleSoftAddress = 0x0801;

    /// <summary>
    ///  The image a target's <c>image.boot</c> gives for the BIN form, which BASIC.SYSTEM's <c>STARTUP</c> runs.
    /// </summary>
    internal const string BasicBoot = "basic";

    /// <summary>
    ///  ProDOS's BASIC, the system file the BIN form's disk boots.
    /// </summary>
    internal const string BasicSystem = "BASIC.SYSTEM";

    /// <summary>
    ///  The AppleSoft program BASIC.SYSTEM runs as it starts.
    /// </summary>
    internal const string Startup = "STARTUP";

    /// <summary>
    ///  The name a system file ends in, which ProDOS looks for as it starts.
    /// </summary>
    internal const string SystemSuffix = ".SYSTEM";

    // ProDOS's own file on its disk, which its boot blocks load.
    private const string ProDosFile = "PRODOS";

    // The most characters a ProDOS name has.
    private const int NameLength = 15;

    /// <inheritdoc/>
    internal override string Name => "prodos";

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
    /// <remarks>
    ///  <para>
    ///   <c>system</c>, the program as ProDOS's system file, and <c>basic</c>, the BIN form, which BASIC.SYSTEM's
    ///   <c>STARTUP</c> runs.
    ///  </para>
    /// </remarks>
    internal override IReadOnlyList<string> Boots { get; } = ["system", BasicBoot];

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    internal override bool TakesBootImage => true;

    /// <inheritdoc/>
    internal override bool NeedsUsersMedia => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ProDOS boots and starts the program in a few of the machine's seconds; a launch that has not started it in 30
    ///   has failed, such as at ProDOS's error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 30;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".po"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The disk goes in slot 6's Disk II, the SDK's firmware's, which boots it as the machine powers on. ProDOS needs
    ///   64K: the II Plus's language card, in slot 0, which its launch has by default, and the IIe's own. The launch
    ///   fails, naming ProDOS 2.4.3, when the build found no ProDOS to put on the disk.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        string where = $"{target.Project.File}: target {target.Name}";
        if (target.Machine.Id == "apple2-iiplus" && launch.String("slot0") is { } slot0 && slot0 != "languageCard")
        {
            throw new ProjectException(
                $"{where}: ProDOS needs 64K, which the II Plus has with its language card in slot 0, so a prodos target's options and its launch cannot give 'slot0' {slot0}.");
        }

        foreach (string option in (string[])["diskImage", "diskController", "diskBootRom", "diskSequencerRom", "sequencerLayout", "diskSectors"])
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{where}: a prodos target boots its own disk in slot 6's 16-sector Disk II, so its options and its launch cannot give '{option}'.");
            }
        }

        if (target.BuildsImage && Find(target) is null)
        {
            BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, BootSet);
            throw new ProjectException($"{where}: it boots its ProDOS disk, but {BootMedia.Missing(set, BootMedia.Roots(set, target.BootImage))}.");
        }

        launch["diskController"] = "diskII";
    }

    /// <inheritdoc/>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        if (target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of ProDOS 2.4.3's disk";
        }

        if (target.BasicFiles().Count == 0) { yield break; }
        if (!target.BuildsImage)
        {
            yield return "its basic sources go on its disk, which \"image\": false leaves out";
        }
        else if (target.ImageBoot != BasicBoot)
        {
            yield return $"its basic sources need BASIC.SYSTEM, which its disk has only with \"image\": {{ \"boot\": \"{BasicBoot}\" }}";
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string program = ProgramName(target);
        bool basic = target.ImageBoot == BasicBoot;
        (int start, byte[] bytes) = basic ? ProjectBuild.Image(build) : SystemProgram(build);
        string binary = basic
            ? $"the binary is the BIN file {program}, which loads at ${start:X4}"
            : $"the binary is the system file {program}, which ProDOS loads at ${start:X4}";

        if (!target.BuildsImage)
        {
            return new(File: null, FileKind: null, Image: null, ImageKind: null, binary);
        }

        if (Find(target) is not { } system)
        {
            // Without the disk the BASIC sources are still read, so that their errors as BASIC fail the build; their
            // names are checked only as the disk is built.
            BasicDialect dialect = BasicSources.AppleDialect(target);
            foreach (string source in target.BasicFiles()) { BasicSources.Read(target, source, dialect); }
            BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, BootSet);
            return new(File: null, FileKind: null, Image: null, ImageKind: null, binary,
                BootMedia.Missing(set, BootMedia.Roots(set, target.BootImage)));
        }

        string disk = Beside(build, ".po");
        File.WriteAllBytes(disk, Disk(build, File.ReadAllBytes(system)));
        string started = target.BasicEntry is { } entry ? BasicName(entry) : program;
        return new(File: null, FileKind: null, disk, "ProDOS disk", basic
            ? $"boot the disk, and BASIC.SYSTEM's {Startup} runs {started}"
            : $"boot the disk, and ProDOS starts {program}");
    }

    /// <summary>
    ///  Builds a target's ProDOS disk from ProDOS's own: its boot blocks and <c>PRODOS</c>, then the program as its
    ///  system file, then the target's files; or, for the BIN form, <c>BASIC.SYSTEM</c>, <c>STARTUP</c>, the
    ///  program as a BIN file and the BASIC sources as BAS files before the target's files.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <param name="system">ProDOS 2.4.3's disk, in ProDOS order.</param>
    /// <returns>The disk's 143,360 bytes, in ProDOS order.</returns>
    /// <exception cref="ProjectException">
    ///  ProDOS's disk has no <c>PRODOS</c> (or, for the BIN form, <c>BASIC.SYSTEM</c>), a file's name is not a ProDOS
    ///  name or is taken, a BASIC source has errors, or the files do not fit.
    /// </exception>
    /// <exception cref="IOException">A file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read.</exception>
    internal static byte[] Disk(TargetBuild build, byte[] system)
    {
        ProjectTarget target = build.Target;
        string where = $"{target.Project.File}: target {target.Name}";
        bool basic = target.ImageBoot == BasicBoot;
        (int start, byte[] bytes) = basic ? ProjectBuild.Image(build) : SystemProgram(build);
        string program = ProgramName(target);
        if (basic && program is ProDosFile or BasicSystem or Startup)
        {
            throw new ProjectException(
                $"{where}: the program would be {program} on the disk, a file ProDOS or BASIC.SYSTEM needs; give the project another 'name'.");
        }

        SosVolumeBuilder builder = new(SosEnvironment.VolumeName(target));
        try
        {
            SosVolume source = SosVolume.Read(system, proDosOrder: true);
            builder.BootFrom(source);
            builder.Add(source, ProDosFile);

            // ProDOS runs the volume's first system file, so BASIC.SYSTEM comes before any other.
            if (basic) { builder.Add(source, BasicSystem); }
        }
        catch (Exception exception) when (exception is InvalidDataException or FileNotFoundException)
        {
            throw new ProjectException($"{where}: ProDOS's disk cannot be read: {exception.Message}");
        }

        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase), ProDosFile, program];
        try
        {
            if (basic)
            {
                names.UnionWith([BasicSystem, Startup]);
                builder.Add(Startup, AppleSoftType, AppleSoftAddress, StartupProgram(build, start, program));
                builder.Add(program, BinaryType, start, bytes);
                AddBasic(builder, target, names);
            }
            else
            {
                builder.Add(program, SystemType, start, bytes);
            }

            foreach (TargetFile data in target.Files)
            {
                string name = data.Name ?? Path.GetFileName(data.Path).ToUpperInvariant();
                if (!IsName(name))
                {
                    throw new ProjectException(
                        $"{where}: '{name}' is not a ProDOS file name, 1 to {NameLength} letters, digits and periods from a letter; give its file a 'name'.");
                }

                if (!names.Add(name))
                {
                    throw new ProjectException($"{where}: two files on the disk are named {name.ToUpperInvariant()}.");
                }

                builder.Add(name, BinaryType, data.Address ?? 0, File.ReadAllBytes(data.Path));
            }
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidOperationException)
        {
            throw new ProjectException($"{where}: its files do not fit on a ProDOS disk: {exception.Message}");
        }

        return builder.Build(proDosOrder: true);
    }

    /// <summary>
    ///  Gets a target's program as ProDOS loads it: its load address, which must be <c>$2000</c>, and its bytes,
    ///  checked to start at its entry or with a <c>JMP</c>.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The load address and the bytes.</returns>
    /// <exception cref="ProjectException">
    ///  The program does not load at <c>$2000</c>, or neither starts at its entry nor with a <c>JMP</c>.
    /// </exception>
    internal static (int Start, byte[] Bytes) SystemProgram(TargetBuild build)
    {
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        string where = $"{build.Target.Project.File}: target {build.Target.Name}";
        if (start != LoadAddress)
        {
            throw new ProjectException(
                $"{where}: ProDOS loads a system file at ${LoadAddress:X4}, but the program starts at ${start:X4}; place it at ${LoadAddress:X4}.");
        }

        bool jumps = bytes.Length >= 3 && bytes[0] == SosEnvironment.Jump;
        return build.Entry == start || jumps
            ? (start, bytes)
            : throw new ProjectException(
                $"{where}: ProDOS starts a system file at its first byte, ${start:X4}, but the entry is ${build.Entry:X4}; start the program at its entry, or with jmp on to it.");
    }

    /// <summary>
    ///  Gets the name of a target's program on its disk: its project's name in capitals, its letters, digits and
    ///  periods, from a letter, cut to eight, then <c>.SYSTEM</c>; or for the BIN form, cut to 15.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, such as <c>ADVENTUR.SYSTEM</c>, or <c>ADVENTURE</c>.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = SosEnvironment.VolumeName(target);
        return target.ImageBoot == BasicBoot
            ? name[..Math.Min(name.Length, NameLength)]
            : name[..Math.Min(name.Length, NameLength - SystemSuffix.Length)] + SystemSuffix;
    }

    /// <summary>
    ///  Gets the name a BASIC source has on the disk: its file's name up to its first dot, in capitals, its letters and
    ///  digits, cut to 15.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name, or <c>PROGRAM</c> when that does not start with a letter.</returns>
    internal static string BasicName(string path)
    {
        string name = new([.. BasicSources.Stem(path).ToUpperInvariant().Where(char.IsAsciiLetterOrDigit)]);
        return name.Length == 0 || !char.IsAsciiLetter(name[0]) ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    /// <summary>
    ///  Builds the BIN form's <c>STARTUP</c>: one AppleSoft line that <c>RUN</c>s the project's BASIC entry, or
    ///  <c>BRUN</c>s the program, or <c>BLOAD</c>s it and <c>CALL</c>s its entry where that is not its first byte.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <param name="start">The program's load address.</param>
    /// <param name="program">The program's name on the disk.</param>
    /// <returns>The program's bytes, as AppleSoft keeps it at <c>$0801</c>.</returns>
    /// <exception cref="ProjectException">The line does not parse.</exception>
    internal static byte[] StartupProgram(TargetBuild build, int start, string program)
    {
        string text = build.Target.BasicEntry is { } entry
            ? $"10 PRINT CHR$(4);\"RUN {BasicName(entry)}\"\n"
            : build.Entry == start
                ? $"10 PRINT CHR$(4);\"BRUN {program}\"\n"
                : $"10 PRINT CHR$(4);\"BLOAD {program}\":CALL {build.Entry}\n";

        BasicProgram startup = BasicProgram.Parse(text, BasicDialect.AppleSoft).Program
            ?? throw new ProjectException($"{build.Target.Project.File}: target {build.Target.Name}: {Startup} does not parse.");

        return startup.ToImage(address: AppleSoftAddress);
    }

    // Adds a BIN form target's BASIC sources as BAS files, each read as the machine's AppleSoft.
    private static void AddBasic(SosVolumeBuilder builder, ProjectTarget target, HashSet<string> names)
    {
        BasicDialect dialect = BasicSources.AppleDialect(target);
        foreach (string source in target.BasicFiles())
        {
            string name = BasicName(source);
            if (!names.Add(name))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: two files on the disk are named {name}, one of them {source}; rename the BASIC source.");
            }

            BasicProgram basic = BasicSources.Read(target, source, dialect);
            builder.Add(name, AppleSoftType, AppleSoftAddress, basic.ToImage(address: AppleSoftAddress));
        }
    }

    // The disk of ProDOS 2.4.3, found by its hash, or null.
    private static string? Find(ProjectTarget target)
    {
        BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, BootSet);
        return BootMedia.Find(set, BootMedia.Roots(set, target.BootImage))?.Values.Single();
    }

    // A ProDOS file name: 1 to 15 letters, digits and periods, starting with a letter.
    private static bool IsName(string name) =>
        name.Length is > 0 and <= NameLength
            && char.IsAsciiLetter(name[0])
            && name.All(character => char.IsAsciiLetterOrDigit(character) || character == '.');
}
