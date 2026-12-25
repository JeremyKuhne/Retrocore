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
///  The <c>cpm</c> environment: a CP/M 2.2 program as a <c>.COM</c> file, which the CCP loads at <c>$0100</c> and runs
///  when its name is typed at the prompt: on the Kaypro II, the TRS-80 Model 4, the Altair, the IMSAI, and the Apple II
///  Plus and IIe with the Z-80 SoftCard.
/// </summary>
/// <remarks>
///  <para>
///   Its file, <c>&lt;name&gt;.com</c>, is the program's bytes from <c>$0100</c>, where the CCP loads and starts every
///   command, so the program's entry is its first byte, or its first byte is a <c>JP</c> to it. CP/M is not an SDK
///   source, so the disk is the machine's CP/M system disk, found by its hash (<see cref="BootMedia"/>), with the
///   program added as <c>&lt;NAME&gt;.COM</c> and the target's <c>files</c> under their names (<see cref="CpmDisk"/>,
///   in the machine's sector order, <see cref="CpmSectorOrder"/>): the Kaypro II's as <c>&lt;name&gt;.img</c>, the
///   Model 4's (Montezuma Micro's CP/M 2.2) as <c>&lt;name&gt;.dmk</c>, the Altair's (CP/M 2.2b, 56K) and
///   the IMSAI's (CP/M 2.2, 54K) as <c>&lt;name&gt;.dsk</c>, and the SoftCard's (Microsoft's CP/M 2.20B, 44K) as
///   <c>&lt;name&gt;.dsk</c> in DOS order.
///   Without the system disk the build fails naming it, as a launch does, or with <c>--allow-missing-media</c> writes
///   the program alone. A launch puts the disk in the drive CP/M boots, and once CP/M shows <c>A&gt;</c>, types the
///   program's name; on the Apple II the program runs on the SoftCard's Z80. The Model 4P and the Apple II without its
///   Plus are not built yet.
///  </para>
/// </remarks>
internal sealed class CpmEnvironment : TargetEnvironment
{
    /// <summary>
    ///  The boot media set the Kaypro II's disk is built from.
    /// </summary>
    internal const string KayproSystem = "cpm22-kaypro2";

    // The SoftCard's CP/M disk, Microsoft's 2.20B, which shows 44K on the II Plus and both IIe models: a DOS-order
    // image, which the launch's Disk II reads.
    private static readonly CpmSystem s_softCard = new(
        "cpm22-softcard",
        CpmGeometry.SoftCard,
        ".dsk",
        "SoftCard CP/M disk",
        image => CpmSectorOrder.SoftCard(image),
        (image, records) =>
        {
            byte[] copy = [.. image];
            CpmSectorOrder.SoftCard(copy, records);
            return copy;
        });

    // Each machine's system disk: its boot media set, its geometry, the file the build writes and its kind, and how
    // its image's records are read in CP/M's order and written back into a copy of it.
    private static readonly Dictionary<string, CpmSystem> s_systems = new(StringComparer.Ordinal)
    {
        ["apple2-iiplus"] = s_softCard,
        ["apple2-iie"] = s_softCard,
        ["apple2-iie-enhanced"] = s_softCard,
        ["kaypro2"] = new(KayproSystem, CpmGeometry.KayproII, ".img", "Kaypro II CP/M disk", image => [.. image], (_, records) => records),
        ["trs80-model4"] = new(
            "cpm22-model4",
            CpmGeometry.Model4,
            ".dmk",
            "Model 4 CP/M disk (DMK)",
            image => CpmSectorOrder.Model4(Trs80DiskImage.Read(image, ".dsk").Disk),
            (image, records) =>
            {
                FloppyDisk disk = Trs80DiskImage.Read(image, ".dsk").Disk;
                CpmSectorOrder.Model4(disk, records);
                return DmkFormat.Write(disk);
            }),
        ["altair"] = new(
            "cpm22b-altair",
            CpmGeometry.Altair,
            ".dsk",
            "Altair CP/M disk",
            image => CpmSectorOrder.Altair(image),
            (image, records) =>
            {
                byte[] copy = [.. image];
                CpmSectorOrder.Altair(copy, records);
                return copy;
            }),
        ["imsai"] = new(
            "cpm22-imsai",
            CpmGeometry.Ibm3740,
            ".dsk",
            "IMSAI CP/M disk",
            image => CpmSectorOrder.Ibm3740(image),
            (image, records) =>
            {
                byte[] copy = [.. image];
                CpmSectorOrder.Ibm3740(copy, records);
                return copy;
            })
    };

    /// <summary>
    ///  Where the CCP loads a command and starts it.
    /// </summary>
    internal const int LoadAddress = 0x0100;

    /// <summary>
    ///  The Z80's <c>JP</c>, the 8080's <c>JMP</c>, which may start a program whose entry is not its first byte.
    /// </summary>
    internal const byte Jump = 0xC3;

    /// <summary>
    ///  The most characters a CP/M file's name has, before its type.
    /// </summary>
    internal const int NameLength = 8;

    // The CCP's built-in commands, which it runs before it looks for a file.
    private static readonly HashSet<string> s_builtIn = [with(StringComparer.Ordinal), "DIR", "ERA", "REN", "SAVE", "TYPE", "USER"];

    /// <inheritdoc/>
    internal override string Name => "cpm";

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
    ///   The machine boots CP/M and the CCP loads the program, which the disk's few K free keep small, in a few of the
    ///   machine's seconds, the Model 4's after its CP/M lists the disk and the IMSAI's, after its CP/M runs the commands
    ///   in PROFILE.SUB, in 35; a launch that has not started it in 60 has failed, such as at a disk error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 60;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".com", ".img", ".dmk", ".dsk"];

    /// <inheritdoc/>
    protected override IEnumerable<string> OwnProblems(ProjectTarget target)
    {
        if (!BuildsFor(target.Machine))
        {
            yield return $"the 'cpm' environment builds only for the Kaypro II, the Model 4, the Altair, the IMSAI and the Apple II Plus and IIe with the SoftCard yet, whose CP/M system disks the SDK lists; {target.Machine.Id} needs its own";
        }

        // The CCP runs its own commands of these names rather than a file's.
        if (s_builtIn.Contains(ProgramName(target)))
        {
            yield return $"its program would be {ProgramName(target)}.COM, which the CCP's own {ProgramName(target)} command stands in for when its name is typed; give the project another 'name'";
        }

        if (target.BootImage is { } folder && !Directory.Exists(folder))
        {
            yield return $"its 'bootImage', {folder}, is not a folder of its CP/M disk";
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The launch puts its own disk in the drive CP/M boots and types the program's name, so a target cannot give
    ///   <c>disks</c> or <c>command</c>, nor on the Model 4, the Altair and the IMSAI <c>diskController</c>, which
    ///   the launch fits,
    ///   nor on the Altair <c>proms</c> or <c>startProm</c>, as it boots through DBL, or <c>console</c>, as CP/M 2.2b's console is the
    ///   2SIO, nor on the Apple II <c>softCard</c> or the Disk II's options, as the launch fits the card in slot 4 and
    ///   the Disk II in slot 6, nor the Mockingboard, or a mouse, 3.5-inch controller, ProFile, Super Serial Card,
    ///   Grappler+ or SCSI card in slot 4, nor on the II Plus a <c>slot0</c> other than its language card; and it fails,
    ///   naming the system disk, when the build found none.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        string where = $"{target.Project.File}: target {target.Name}";
        string[] options = target.Machine.Id switch
        {
            "kaypro2" => ["disks", "command"],
            "altair" => ["disks", "command", "diskController", "proms", "startProm", "console"],
            "imsai" or "trs80-model4" => ["disks", "command", "diskController"],
            _ =>
            [
                "disks", "command", "diskController", "softCard", "diskImage", "diskBootRom", "diskSequencerRom",
                "sequencerLayout", "diskSectors", "dos"
            ]
        };

        foreach (string option in options)
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{where}: a cpm target boots its own disk in drive A and types its program's name, so its options and its launch cannot give '{option}'.");
            }
        }

        // The II Plus boots the SoftCard's CP/M with its language card in slot 0, as its launch fits by default and as the
        // SoftCard's tests run it.
        if (target.Machine.Id == "apple2-iiplus" && launch.String("slot0") is { } slot0 && slot0 != "languageCard")
        {
            throw new ProjectException(
                $"{where}: the II Plus boots the SoftCard's CP/M with its language card in slot 0, so a cpm target's options and its launch cannot give 'slot0' {slot0}.");
        }

        // The card goes in slot 4, which the Mockingboard, or another card put there, would take.
        if (target.Machine.Family == "apple2"
            && ((launch.Bool("mockingboard") ?? launch.String("sound") == "mockingboard")
                || launch.Int("mouse") == 4
                || launch.Int("disk35") == 4
                || InSlot4("proFiles")
                || InSlot4("superSerialCards")
                || InSlot4("grapplerCards")
                || InSlot4("scsiCards")))
        {
            throw new ProjectException(
                $"{where}: a cpm target on the Apple II puts the SoftCard in slot 4, so its options and its launch cannot put the Mockingboard, a mouse, a 3.5-inch controller, a ProFile, a Super Serial Card, a Grappler+ or a SCSI card there.");
        }

        bool InSlot4(string option) => launch[option] is JsonArray cards
            && cards.Any(card => card is JsonObject entry && entry.Int("slot") == 4);

        if (target.Machine.Family == "apple2")
        {
            // The card in slot 4, as its CP/M disks expect, and the Disk II in slot 6.
            launch["softCard"] = 4;
            launch["diskController"] = "diskII";
        }
        else if (target.Machine.Id != "kaypro2")
        {
            launch["diskController"] = true;
        }

        if (target.BuildsImage && Find(target) is null)
        {
            BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, SystemOf(target).Set);
            throw new ProjectException($"{where}: it boots its CP/M disk, but {BootMedia.Missing(set, BootMedia.Roots(set, target.BootImage))}.");
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string name = ProgramName(target);
        (int start, byte[] bytes) = Command(build);
        string file = Beside(build, ".com");
        File.WriteAllBytes(file, bytes);
        if (!target.BuildsImage)
        {
            return new(file, "CP/M command (.COM)", Image: null, ImageKind: null, $"put it on a CP/M disk as {name}.COM, and type {name} at the prompt");
        }

        CpmSystem machine = SystemOf(target);
        if (Find(target) is not { } system)
        {
            BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, machine.Set);
            return new(file, "CP/M command (.COM)", Image: null, ImageKind: null,
                $"put it on a CP/M disk as {name}.COM, and type {name} at the prompt",
                BootMedia.Missing(set, BootMedia.Roots(set, target.BootImage)));
        }

        byte[] original = KryoFluxImage.ReadFile(system);
        byte[] image = machine.Records(original);
        string where = $"{target.Project.File}: target {target.Name}";
        try
        {
            CpmDisk.Add(image, machine.Geometry, name, "COM", bytes);
            foreach (TargetFile data in target.Files)
            {
                string full = data.Name ?? Path.GetFileName(data.Path).ToUpperInvariant();
                if (data.Address is not null)
                {
                    throw new ProjectException($"{where}: {full} goes on the CP/M disk as a file, which keeps no load address, so it cannot give 'address'.");
                }

                int dot = full.IndexOf('.', StringComparison.Ordinal);
                (string fileName, string type) = dot < 0 ? (full, "") : (full[..dot], full[(dot + 1)..]);
                if (!CpmDisk.IsName(fileName, 8) || !(type.Length == 0 || CpmDisk.IsName(type, 3)))
                {
                    throw new ProjectException(
                        $"{where}: '{full}' is not a name the SDK puts on a CP/M disk, 1 to 8 capital letters and digits from a letter, then a type of up to 3, also from a letter; give its file a 'name'.");
                }

                CpmDisk.Add(image, machine.Geometry, fileName, type, File.ReadAllBytes(data.Path));
            }
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidOperationException)
        {
            // The system disks have a few K free, as their own files fill the rest: the Kaypro's 4K, the Model 4's 10K.
            throw new ProjectException($"{where}: on the CP/M disk: {exception.Message}");
        }

        string disk = Beside(build, machine.Extension);
        File.WriteAllBytes(disk, machine.Image(original, image));
        return new(file, "CP/M command (.COM)", disk, machine.ImageKind, $"boot the disk in drive A, and type {name} at A>");
    }

    /// <summary>
    ///  Gets a target's program as the CCP loads it: its bytes from <c>$0100</c>, checked to start at its entry or with a
    ///  <c>JP</c> to it.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <returns>The load address and the bytes.</returns>
    /// <exception cref="ProjectException">
    ///  The program does not load at <c>$0100</c>, or neither starts at its entry nor with a <c>JP</c> to it.
    /// </exception>
    internal static (int Start, byte[] Bytes) Command(TargetBuild build)
    {
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        string where = $"{build.Target.Project.File}: target {build.Target.Name}";
        if (start != LoadAddress)
        {
            throw new ProjectException($"{where}: the CCP loads a command at ${LoadAddress:X4}, but the program starts at ${start:X4}; place it at ${LoadAddress:X4}.");
        }

        bool jumps = bytes.Length >= 3 && bytes[0] == Jump && (bytes[1] | (bytes[2] << 8)) == build.Entry;
        return build.Entry == start || jumps
            ? (start, bytes)
            : throw new ProjectException(
                $"{where}: the CCP starts a command at its first byte, ${start:X4}, but the entry is ${build.Entry:X4}; start the program at its entry, or with JP to it.");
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

    // The machine's CP/M disk, found by its hash, or null.
    private static string? Find(ProjectTarget target)
    {
        BootMediaSet set = BootMedia.Named(SdkModules.SdkDirectory, SystemOf(target).Set);
        return BootMedia.Find(set, BootMedia.Roots(set, target.BootImage))?.Values.Single();
    }

    private static CpmSystem SystemOf(ProjectTarget target) => s_systems[target.Machine.Id];
}
