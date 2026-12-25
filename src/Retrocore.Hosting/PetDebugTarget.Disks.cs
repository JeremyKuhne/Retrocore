// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class PetDebugTarget
{
    /// <summary>
    ///  The IEEE-488 device numbers a disk unit can take.
    /// </summary>
    internal const int FirstDiskAddress = 8;

    /// <summary>
    ///  The last IEEE-488 device number a disk unit can take.
    /// </summary>
    internal const int LastDiskAddress = 15;

    /// <summary>
    ///  The drive models a unit can be, in the order Add Card lists them.
    /// </summary>
    internal static readonly string[] DiskModels = ["4040", "2040"];

    /// <summary>
    ///  Gets or sets the drives' ROMs by model, <c>4040</c> and <c>2040</c>, for disk units added while the machine
    ///  runs: the dumps found, and the SDK's build of a model's once a unit has needed it.
    /// </summary>
    internal Dictionary<string, Cbm4040Roms> DiskRoms { get; set; } = [];

    /// <summary>
    ///  Gets or sets the directory of the SDK's sources for the drives' ROMs, which a 4040 or 2040 is built from when
    ///  MAME's set is not found, or null when they are not there.
    /// </summary>
    internal string? SdkDosDirectory { get; set; }

    /// <summary>
    ///  Loads the drives' ROMs from MAME's sets: the 4040's <c>c4040</c> in a directory, its <c>c4040</c>,
    ///  <c>pet2001n</c> or <c>pet4016</c> folder, or a <c>c4040</c> folder beside it; the 2040's <c>c2040</c> likewise.
    /// </summary>
    /// <param name="directory">The directory, or null.</param>
    /// <returns>The ROMs found, by model.</returns>
    internal static Dictionary<string, Cbm4040Roms> LoadDiskRoms(string? directory)
    {
        Dictionary<string, Cbm4040Roms> roms = [];
        if (string.IsNullOrWhiteSpace(directory)) { return roms; }
        string full = Path.GetFullPath(directory);
        string parent = Path.GetDirectoryName(full) ?? full;
        foreach (string folder in (string[])[Path.Join(full, "c4040"), full, Path.Join(full, "pet2001n"), Path.Join(full, "pet4016"), Path.Join(parent, "c4040")])
        {
            if (HasAll(folder, s_4040Files))
            {
                roms["4040"] = Cbm4040Roms.LoadFromDirectory(folder);
                break;
            }
        }

        foreach (string folder in (string[])[Path.Join(full, "c2040"), full, Path.Join(parent, "c2040")])
        {
            if (HasAll(folder, s_2040Files))
            {
                roms["2040"] = Cbm4040Roms.Load2040FromDirectory(folder);
                break;
            }
        }

        return roms;

        static bool HasAll(string folder, string[] files) => files.All(file => File.Exists(Path.Join(folder, file)));
    }

    // The chips each drive loads, all of which a folder must hold: a set missing one falls through to the next folder.
    private static readonly string[] s_4040Files = ["901468-14.uj1", "901468-15.ul1", "901468-16.uh1", "901466-04.uk3", "901467.uk6"];
    private static readonly string[] s_2040Files = ["901468-06.ul1", "901468-07.uh1", "901466-01.uk3", "901467.uk6"];

    /// <summary>
    ///  Connects the launch's disk units and puts its disks in them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>diskUnits</c> lists the units' device numbers, 8-15, and <c>diskModel</c> says what they are, 4040 (the
    ///   default) or 2040; <c>disks</c> lists images (<c>.d64</c>, <c>.d67</c>, <c>.g64</c> or flux) for unit 8's drive 0,
    ///   its drive 1, then the next unit's, a null leaving a drive empty. Disks without units connect as many units,
    ///   from 8, as they need. With neither, a BASIC 4 PET gets one unit as 8 when it has ROMs for it, and an empty
    ///   <c>diskUnits</c> leaves it out. The ROMs are MAME's <c>c4040</c> or <c>c2040</c> set, in
    ///   <c>driveRomDirectory</c>, else the folder its dumps are looked for in (<see cref="LaunchRoms.Folders"/>);
    ///   without MAME's set, a drive runs the SDK's build of its ROMs (<see cref="Cbm4040SdkModules"/>).
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="folders">The folders the PET's dumps are looked for in.</param>
    /// <exception cref="ArgumentException">A number, model or path is invalid, or the ROMs are missing.</exception>
    internal void LaunchDisks(JsonObject args, List<string> folders)
    {
        DiskRoms = LoadDiskRoms(args.String("driveRomDirectory"));
        foreach (string folder in folders)
        {
            bool named = LaunchRoms.IsNamed(args, "RETROCORE_PET_ROMS", folder);
            foreach ((string found, Cbm4040Roms roms) in LaunchRoms.LoadFrom(folder, named, LoadDiskRoms) ?? [])
            {
                DiskRoms.TryAdd(found, roms);
            }
        }

        string model = args.String("diskModel") ?? "4040";
        if (!DiskModels.Contains(model)) { throw new ArgumentException("diskModel is 4040 or 2040."); }

        string?[] disks = args.ImagePaths("disks", "game.d64");
        List<int> units = [];

        // Anything but a list of numbers is a mistake, not a request for the default units.
        if (args["diskUnits"] is { } listed && listed is not JsonArray && listed.GetValueKind() != JsonValueKind.Null)
        {
            throw new ArgumentException("diskUnits must be a list of device numbers, 8 to 15, such as [8].");
        }

        if (args.Array("diskUnits") is { } numbers)
        {
            foreach (JsonNode? number in numbers)
            {
                int address = number is JsonValue value && value.TryGetValue(out int whole)
                    ? whole
                    : throw new ArgumentException("diskUnits holds device numbers, 8 to 15.");

                if (address is < FirstDiskAddress or > LastDiskAddress || units.Contains(address))
                {
                    throw new ArgumentException("diskUnits holds different device numbers, 8 to 15.");
                }

                units.Add(address);
            }
        }
        else
        {
            for (int unit = 0; unit < (disks.Length + 1) / 2; unit++) { units.Add(FirstDiskAddress + unit); }

            // The 4000 series came with a 4040 beside it: BASIC 4's disk commands talk to device 8.
            if (units.Count == 0 && _machine.Model.BasicVersion() == 4 && HasRoms(model))
            {
                units.Add(FirstDiskAddress);
            }
        }

        if (disks.Length > units.Count * 2)
        {
            throw new ArgumentException($"disks names {disks.Length} images for {units.Count * 2} drives.");
        }

        if (units.Count == 0) { return; }
        Cbm4040Roms driveRoms = RomsFor(model);
        List<Cbm4040> added = [.. units.Select(address => _machine.AddDisk(driveRoms, address))];
        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is not { } path) { continue; }
            Cbm4040 unit = added[index / 2];
            Insert(index % 2 == 0 ? unit.Drive0 : unit.Drive1, path);
        }
    }

    // Whether a model can be added: its dumps were found, or the SDK's sources for it are there.
    private bool HasRoms(string model) =>
        DiskRoms.ContainsKey(model)
            || (SdkDosDirectory is { } directory && Cbm4040SdkModules.HasSources(directory, model));

    // A model's ROMs: MAME's set when the launch found it, else the SDK's build, assembled the first time a unit needs
    // it (for a 4040, DOS 2.0's second revision, as MAME's default); or why there are none.
    private Cbm4040Roms RomsFor(string model)
    {
        if (DiskRoms.TryGetValue(model, out Cbm4040Roms? roms)) { return roms; }
        if (SdkDosDirectory is { } directory && Cbm4040SdkModules.HasSources(directory, model))
        {
            Func<string, Cbm4040Roms> build = model == "2040"
                ? Cbm4040SdkModules.Build2040Roms
                : folder => Cbm4040SdkModules.BuildRoms(directory: folder);

            roms = build(directory);
            DiskRoms[model] = roms;
            return roms;
        }

        throw new ArgumentException(
            $"A {model} needs MAME's c{model} ROM set, in driveRomDirectory or beside the PET's dumps.");
    }

    // A row for each device number a disk unit can take: the unit, with its two drives, or a free number.
    private IEnumerable<HardwareRow> DiskRows()
    {
        for (int address = FirstDiskAddress; address <= LastDiskAddress; address++)
        {
            string id = $"ieee{address}";
            string name = $"Device {address}";
            if (_machine.Disks.FirstOrDefault(unit => unit.Address == address) is { } unit)
            {
                string dos = unit.Model == "2040" ? "DOS 1.2" : "DOS 2.0";
                yield return new(
                    id,
                    name,
                    $"{unit.Model} dual disk drive",
                    $"A {unit.Model} on the IEEE-488 bus as device {address}, {dos} on its 6502 and its controller's 6504.",
                    [unit.Drive0.Id, unit.Drive1.Id],
                    ["removeCard"]);
            }
            else
            {
                string[] available = [.. DiskModels.Where(HasRoms)];
                string description = available.Length == 0
                    ? "Free. A 4040 or 2040 needs MAME's c4040 or c2040 ROM set, in driveRomDirectory or beside the PET's dumps."
                    : $"Free: Add Card connects a {string.Join(" or ", available)} dual drive as device {address}.";

                yield return new(id, name, "empty", description, Actions: available.Length == 0 ? null : ["addCard"]);
            }
        }
    }

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args)
    {
        int address = id.StartsWith("ieee", StringComparison.Ordinal) && int.TryParse(id.AsSpan(4), out int number)
            ? number
            : -1;

        bool present = _machine.Disks.Any(unit => unit.Address == address);
        switch (action)
        {
            case "add4040" or "add2040" when address is >= FirstDiskAddress and <= LastDiskAddress && !present:
                _machine.AddDisk(RomsFor(action[3..]), address);
                break;
            case "removeCard" when present:
                _machine.RemoveDisk(address);
                break;
            default:
                throw new ArgumentException($"The {id} hardware does not support {action}.");
        }
    }

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public override JsonObject? Cards()
    {
        JsonObject cards = [];
        for (int address = FirstDiskAddress; address <= LastDiskAddress; address++)
        {
            cards[$"{address}"] = _machine.Disks.FirstOrDefault(unit => unit.Address == address)?.Model ?? "empty";
        }

        return cards;
    }

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public override IEnumerable<string> RestoreCards(JsonObject cards)
    {
        List<string> problems = [];
        foreach ((string key, JsonNode? node) in cards)
        {
            string? card = node?.GetValueKind() == JsonValueKind.String ? node.GetValue<string>() : null;
            bool known = card == "empty" || (card is not null && DiskModels.Contains(card));
            if (!int.TryParse(key, out int address) || address is < FirstDiskAddress or > LastDiskAddress || !known)
            {
                problems.Add($"Device {key} cannot take the saved '{node}'.");
                continue;
            }

            Cbm4040? present = _machine.Disks.FirstOrDefault(unit => unit.Address == address);
            if (present is not null && present.Model != card)
            {
                _machine.RemoveDisk(address);
                present = null;
            }

            if (card is null or "empty" || present is not null) { continue; }
            if (HasRoms(card)) { _machine.AddDisk(RomsFor(card), address); }
            else { problems.Add($"Device {address}'s {card} needs MAME's c{card} ROM set."); }
        }

        return problems;
    }

    /// <summary>
    ///  Puts a disk in a drive, a G64, D64 or D67 image, which saves back to its file, or flux captures, which save only as
    ///  another. The image is read before the disk in the drive comes out, so a file that cannot be read, or is a format
    ///  the drive does not take (a 1571's D71 or G71), leaves it in.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's path.</param>
    internal static void Insert(CommodoreFloppyDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        (CommodoreDisk disk, CommodoreDiskCodec? codec, string read) = CommodoreDiskCodec.LoadAny(bytes);
        if (!drive.Takes(read))
        {
            string formats = string.Join(" or ", drive.Info.Formats.Select(format => "." + format));
            throw new ArgumentException($"{drive.Info.Name} takes {formats} images, not .{read.ToLowerInvariant()}.");
        }

        drive.Eject();
        drive.Insert(disk, full, read);
        MediaActions.Register(disk, full, codec, own);
    }

    // A drive's actions: insert, eject and writeProtect; saving is the session's.
    private static void DriveAction(CommodoreFloppyDrive drive, string action, JsonObject args)
    {
        switch (action)
        {
            case "insert":
                Insert(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case "eject":
                drive.Eject();
                break;
            case "writeProtect":
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            default:
                throw new ArgumentException($"{drive.Info.Name} does not support {action}.");
        }
    }

    private JsonArray DiskState() => _machine.Disks.SelectMany(unit => (CommodoreFloppyDrive[])[unit.Drive0, unit.Drive1])
        .Select(drive => (JsonNode)new JsonObject
        {
            ["device"] = drive.Id,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["writeProtected"] = drive.Disk?.IsWriteProtected ?? false,
            ["track"] = drive.Head.Track,
            ["motor"] = drive.Motor
        }).ToJsonArray();
}
