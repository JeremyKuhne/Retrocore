// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>sos</c> environment: an Apple III program as SOS.INTERP on a SOS 1.3 boot disk, built from
///  the SDK's sources or with the SOS of the user's own disk, which SOS loads at a fixed address and starts at its first byte.
/// </summary>
/// <remarks>
///  <para>
///   Its file, <c>&lt;name&gt;.interp</c>, is the program as SOS.INTERP: its header and the bytes from its load
///   address, which the map places at the top of the interpreter's bank, ending at or below <c>$9FFF</c>. SOS starts
///   an interpreter at its first byte, so the program's entry is its first byte, or its first byte is a <c>JMP</c>,
///   which the build checks is there, not where it goes; the program
///   goes on from it to its entry, where a launch stops, or the launch reports that it did not. The disk, <c>&lt;name&gt;.dsk</c> in DOS order,
///   holds SOS's boot loader, SOS.KERNEL, a SOS.DRIVER with the console's driver, the program as SOS.INTERP, and
///   the target's <c>files</c>, each a BIN file (type <c>$06</c>) whose aux type is its <c>address</c>, or 0, for a
///   program to read with SOS's OPEN and READ. The volume is named for the project. <c>"image": false</c> leaves the
///   disk out. A launch boots the disk in the built-in drive, <c>.D1</c>, as the machine powers on.
///  </para>
/// </remarks>
internal sealed class SosEnvironment : TargetEnvironment
{
    /// <summary>
    ///  The SOS file type of a binary file, which the target's files are.
    /// </summary>
    internal const int BinaryType = 0x06;

    /// <summary>
    ///  The 6502's <c>JMP</c>, which may start a program whose entry is not its first byte.
    /// </summary>
    internal const byte Jump = 0x4C;

    // The most characters a SOS name has.
    private const int NameLength = 15;

    /// <inheritdoc/>
    internal override string Name => "sos";

    /// <inheritdoc/>
    internal override bool TakesFiles => true;

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The boot ROM reads the loader, which loads SOS, its driver and the interpreter, in several of the machine's
    ///   seconds; a launch that has not started the program in sixty has failed, such as at SOS's error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 60;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".interp", ".dsk"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The disk goes in the built-in drive, <c>.D1</c>, which the boot ROM boots.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        if (launch.ContainsKey("disks"))
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: a sos target boots its own disk in .D1, so its options and its launch cannot give 'disks'.");
        }

        if (target.BuildsImage && !HasSos(target) && FindSos(target) is null)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: it boots its SOS disk, but {NoSos(target)}.");
        }
    }

    /// <inheritdoc/>
    internal override bool TakesBootImage => true;

    /// <inheritdoc/>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        if (target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of a SOS 1.3 disk";
        }
    }

    // The disks whose SOS a target's disk can have, by their ids in the boot media's catalog.
    private static readonly string[] s_systems = ["sos13-utilities", "sos13-business-basic"];

    // Whether a target's disk has SOS built from the SDK's sources: sdk/RomSources.props can leave them out, and a target
    // that names a bootImage has the SOS of the disk there.
    private static bool HasSos(ProjectTarget target) => target.BootImage is null && Apple3SdkModules.HasSos;

    private static string? FindSos(ProjectTarget target) =>
        BootMedia.FindFirst(SdkModules.SdkDirectory, s_systems, target.BootImage);

    private static string NoSos(ProjectTarget target) =>
        BootMedia.MissingFirst(SdkModules.SdkDirectory, s_systems, target.BootImage);

    /// <summary>
    ///  Starts a SOS disk around a program with a SOS 1.3 disk's own loader, kernel and console driver, and one drive, as the
    ///  disk built from the SDK's sources has.
    /// </summary>
    /// <param name="system">The path of the SOS disk, in DOS order.</param>
    /// <param name="name">The volume's name.</param>
    /// <param name="start">Where the program loads.</param>
    /// <param name="program">The program.</param>
    /// <returns>The builder, with the loader and SOS's three files.</returns>
    internal static SosVolumeBuilder OnSystem(string system, string name, int start, byte[] program)
    {
        SosVolume volume = SosVolume.Read(File.ReadAllBytes(system), proDosOrder: false);
        SosDriverFile drivers = SosDriverFile.Read(volume.ReadFile("SOS.DRIVER"));
        byte[] header = drivers.Header.ToArray();
        (header[0], header[1]) = (1, 0);
        return SosBootDisk.Create(
            name,
            volume.Block(0),
            volume.ReadFile("SOS.KERNEL"),
            SosDriverFile.Write(header, [.. drivers.Drivers.Where(driver => driver.Name == ".CONSOLE")]),
            SosInterpreterFile.Write(start, program));
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        (int start, byte[] bytes) = Interpreter(build);
        string file = Beside(build, ".interp");
        try
        {
            File.WriteAllBytes(file, SosInterpreterFile.Write(start, bytes));
        }
        catch (ArgumentException exception)
        {
            // SOS loads an interpreter only in $2000-$B7FF; the writer refuses one outside it.
            throw new ProjectException($"{target.Project.File}: target {target.Name}: it is not a SOS interpreter: {exception.Message}");
        }

        if (!target.BuildsImage)
        {
            return new(file, "SOS.INTERP", Image: null, ImageKind: null, "put it on a SOS disk as SOS.INTERP");
        }

        bool sources = HasSos(target);
        string? system = sources ? null : FindSos(target);
        if (!sources && system is null)
        {
            return new(file, "SOS.INTERP", Image: null, ImageKind: null, "put it on a SOS disk as SOS.INTERP", NoSos(target));
        }

        SosVolumeBuilder builder;
        try
        {
            builder = system is null
                ? Apple3SdkModules.BuildSosBootDisk(directory: null, VolumeName(target), start, bytes)
                : OnSystem(system, VolumeName(target), start, bytes);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or FileNotFoundException or InvalidOperationException)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: its SOS boot disk cannot be built: {exception.Message}");
        }

        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase), "SOS.KERNEL", "SOS.DRIVER", "SOS.INTERP"];
        foreach (TargetFile data in target.Files)
        {
            string name = data.Name ?? Path.GetFileName(data.Path).ToUpperInvariant();
            if (!IsName(name))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: '{name}' is not a SOS file name, 1 to {NameLength} letters, digits and periods from a letter; give its file a 'name'.");
            }

            if (!names.Add(name))
            {
                throw new ProjectException($"{target.Project.File}: target {target.Name}: two files on the disk are named {name.ToUpperInvariant()}.");
            }

            byte[] contents = File.ReadAllBytes(data.Path);
            try
            {
                builder.Add(name, BinaryType, data.Address ?? 0, contents);
            }
            catch (Exception exception) when (exception is ArgumentException or InvalidOperationException)
            {
                throw new ProjectException($"{target.Project.File}: target {target.Name}: {name} cannot go on the SOS disk: {exception.Message}");
            }
        }

        string disk = Beside(build, ".dsk");
        File.WriteAllBytes(disk, builder.Build(proDosOrder: false));
        return new(file, "SOS.INTERP", disk, "SOS boot disk", "boot the disk in .D1, and SOS starts the program");
    }

    /// <summary>
    ///  Gets a target's program as SOS loads it: its load address and bytes, checked to start at its entry or with a
    ///  <c>JMP</c> (opcode <c>$4C</c>), from which a program whose entry is elsewhere goes on to it.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The load address and the bytes.</returns>
    /// <exception cref="ProjectException">The program neither starts at its entry nor with a <c>JMP</c>.</exception>
    internal static (int Start, byte[] Bytes) Interpreter(TargetBuild build)
    {
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        bool jumps = bytes.Length >= 3 && bytes[0] == Jump;
        return build.Entry == start || jumps
            ? (start, bytes)
            : throw new ProjectException(
                $"{build.Target.Project.File}: target {build.Target.Name}: SOS starts an interpreter at its first byte, ${start:X4}, but the entry is ${build.Entry:X4}; start the program at its entry, or with jmp on to it.");
    }

    /// <summary>
    ///  Gets a target's volume name: its project's name in capitals, its letters, digits and periods, from a letter, cut
    ///  to fifteen.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROGRAM</c> when none of the project's name is left.</returns>
    internal static string VolumeName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(character => character is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '.')]);
        name = name.TrimStart('.', '0', '1', '2', '3', '4', '5', '6', '7', '8', '9');
        return name.Length == 0 ? "PROGRAM" : name[..Math.Min(name.Length, NameLength)];
    }

    // A SOS file name: 1 to 15 letters, digits and periods, starting with a letter.
    private static bool IsName(string name) =>
        name.Length is > 0 and <= NameLength
            && char.IsAsciiLetter(name[0])
            && name.All(character => char.IsAsciiLetterOrDigit(character) || character == '.');
}
