// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class C64DebugTarget
{
    // The drive model a 64 has unless a launch says a 1581 (Cbm1581Drives.Model): the 1540 is timed for the VIC-20's
    // serial bus, which the 64's 6510, its cycles stolen by the VIC-II, cannot keep up with.
    private const string DiskModel = "1541";

    /// <summary>
    ///  Gets or sets the 1541's ROMs, for drives added while the machine runs: MAME's set the launch found, or the
    ///  SDK's build once a drive has needed one; null until then.
    /// </summary>
    internal Cbm1541Roms? DiskRoms { get; set; }

    private Cbm1581Roms? _roms1581;

    // Whether the drives' ROMs come from the ROM library.
    private bool _isDriveLibrary;

    // Looks for the 1581's ROM as the launch says; run only once a drive needs it, so a bad chip stops no other launch.
    private Func<Cbm1581Roms?>? _find1581;

    /// <summary>
    ///  Gets or sets the directory of the drives' DOS sources the drives run from when MAME's sets are missing, or null
    ///  for the copy beside the host.
    /// </summary>
    internal string? SdkDosDirectory { get; set; }

    /// <summary>
    ///  Connects the launch's drives and puts its disks in them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   As on the VIC-20: <c>diskUnits</c> lists the drives' device numbers, 8-11, and <c>disks</c> lists images
    ///   (<c>.d64</c>, <c>.g64</c>, <c>.nib</c>, <c>.nbz</c> or <c>.d81</c>) for those drives in the order
    ///   <c>diskUnits</c> lists them, a null leaving a drive empty. Disks without units connect as many drives, from 8,
    ///   as they need; with neither, no drive is connected. <c>diskModel</c> is <c>1541</c> (the default) or <c>1581</c>, and a <c>.d81</c>'s drive is a 1581
    ///   whatever it says. The drives' ROMs come from the ROM library, unless <c>romDirectory</c> or
    ///   <c>roms</c>' text says otherwise or there is a <c>driveRomDirectory</c>. Then the 1541's are MAME's <c>c1541</c> set (325302-01 and
    ///   901229-06) in <c>driveRomDirectory</c>, else the folders the 64's dumps are looked for in
    ///   (<see cref="LaunchRoms.Folders"/>), whichever ROMs it runs, or their <c>c64</c> folders, each searched as the
    ///   VIC-20 searches its own; without it, the SDK's build of the same chips from <c>Serial/Dos1541.asm</c>. The
    ///   1581's is MAME's <c>c1581</c> chip 318045-02 in the same folders, or, without <c>romDirectory</c>, in those of the
    ///   128's dumps; without it, the SDK's build from <c>Serial/Dos1581.asm</c>.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="folders">The folders the 64's dumps are looked for in.</param>
    /// <exception cref="ArgumentException">A number, model or path is invalid.</exception>
    /// <exception cref="IOException">MAME's set is missing and the SDK's DOS source cannot be read.</exception>
    /// <exception cref="InvalidDataException">MAME's set is missing and the SDK's DOS source has errors.</exception>
    /// <exception cref="UnauthorizedAccessException">
    ///  MAME's set is missing and the SDK's DOS source cannot be read.
    /// </exception>
    internal void LaunchDisks(JsonObject args, List<string> folders)
    {
        _isDriveLibrary = _romSelector is not null && string.IsNullOrWhiteSpace(args.String("driveRomDirectory"));
        if (!_isDriveLibrary) { FindDumps(args, folders); }

        string model = args.String("diskModel") ?? DiskModel;
        if (model is not (DiskModel or Cbm1581Drives.Model))
        {
            throw new ArgumentException("diskModel is 1541 or 1581 on the 64.");
        }

        string?[] disks = args.ImagePaths("disks", "game.d64");
        List<int> units = Vic20DebugTarget.DiskUnits(args, disks.Length);
        List<ISerialDrive> added = [];
        foreach ((int index, int address) in units.Index())
        {
            added.Add(AddDisk(Cbm1581Drives.ModelFor(disks.ElementAtOrDefault(index), model), address));
        }

        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } path) { Vic20DebugTarget.Insert(added[index].Drive, path); }
        }
    }

    // Finds the drives' dumps, for a launch that names its ROMs the old way.
    private void FindDumps(JsonObject args, List<string> folders)
    {
        DiskRoms = Load(args.String("driveRomDirectory")) ?? folders
            .Select(folder => LaunchRoms.LoadFrom(
                folder,
                LaunchRoms.IsNamed(args, "RETROCORE_C64_ROMS", folder),
                from => Load(from) ?? Load(DumpFolder(from))))
            .FirstOrDefault(roms => roms is not null);

        static Cbm1541Roms? Load(string? directory) => Vic20DebugTarget.LoadDiskRoms(directory).GetValueOrDefault(DiskModel);

        // The cache has the 1581's set beside the 128's, so unless romDirectory names the one folder to look in, the
        // 128's are looked in too.
        _find1581 = () => Cbm1581Drives.Load(args.String("driveRomDirectory"))
            ?? Dumped1581("RETROCORE_C64_ROMS", folders)
            ?? Dumped1581("RETROCORE_C128_ROMS", LaunchRoms.Folders(args, "RETROCORE_C128_ROMS", "c128-roms/extract"));

        Cbm1581Roms? Dumped1581(string variable, List<string> searched) => searched
            .Select(folder => LaunchRoms.LoadFrom(
                folder,
                LaunchRoms.IsNamed(args, variable, folder),
                from => Cbm1581Drives.Load(from) ?? Cbm1581Drives.Load(DumpFolder(from))))
            .FirstOrDefault(roms => roms is not null);
    }

    // Connects a drive of a model.
    private ISerialDrive AddDisk(string model, int address)
    {
        if (_isDriveLibrary && _romSelector is { } selector) { return AddLibraryDisk(selector, model, address); }
        return model == Cbm1581Drives.Model
            ? _machine.AddDisk(_roms1581 ??= Roms1581(), address)
            : _machine.AddDisk(Roms1541(), address);
    }

    // The 1581's ROM: MAME's chip where the launch's folders have it, else the SDK's build of 318045-02.
    private Cbm1581Roms Roms1581() =>
        _find1581?.Invoke() ?? Cbm1581Drives.BuildRoms(directory: SdkDosDirectory);

    // The 1541's ROMs: MAME's set when the launch found it, else the SDK's build of 901229-06, assembled the first
    // time a drive needs it.
    private Cbm1541Roms Roms1541() =>
        DiskRoms ??= Cbm1541SdkModules.BuildRoms(DiskModel, directory: SdkDosDirectory);

    // A row for each device number a drive can take: the drive, or a free number.
    private IEnumerable<HardwareRow> DiskRows()
    {
        for (int address = Vic20DebugTarget.FirstDiskAddress; address <= Vic20DebugTarget.LastDiskAddress; address++)
        {
            string id = $"serial{address}";
            string name = $"Device {address}";
            if (_machine.Disks.FirstOrDefault(unit => unit.Address == address) is { } unit)
            {
                yield return new(
                    id,
                    name,
                    $"{unit.Model} disk drive",
                    $"A {unit.Model} on the serial bus as device {address}, its DOS on its own 6502.",
                    [unit.Drive.Id],
                    ["removeCard"]);
            }
            else
            {
                yield return new(
                    id,
                    name,
                    "empty",
                    $"Free: Add Card connects a 1541 or a 1581 as device {address}.",
                    Actions: ["addCard"]);
            }
        }
    }

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args)
    {
        int address = id.StartsWith("serial", StringComparison.Ordinal) && int.TryParse(id.AsSpan(6), out int number)
            ? number
            : -1;

        bool present = _machine.Disks.Any(unit => unit.Address == address);
        bool free = address is >= Vic20DebugTarget.FirstDiskAddress and <= Vic20DebugTarget.LastDiskAddress
            && !present;

        switch (action)
        {
            case "add1541" when free:
                AddDisk(DiskModel, address);
                break;
            case "add1581" when free:
                AddDisk(Cbm1581Drives.Model, address);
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
        for (int address = Vic20DebugTarget.FirstDiskAddress; address <= Vic20DebugTarget.LastDiskAddress; address++)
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
            bool known = card is "empty" or DiskModel or Cbm1581Drives.Model;
            if (!int.TryParse(key, out int address)
                || address is < Vic20DebugTarget.FirstDiskAddress or > Vic20DebugTarget.LastDiskAddress
                || !known)
            {
                problems.Add($"Device {key} cannot take the saved '{node}'.");
                continue;
            }

            ISerialDrive? present = _machine.Disks.FirstOrDefault(unit => unit.Address == address);
            if (present is not null && present.Model != card)
            {
                _machine.RemoveDisk(address);
                present = null;
            }

            if (card is not { } model || model == "empty" || present is not null) { continue; }
            try
            {
                if (RestoreDisk(model, address) is { } missing) { problems.Add(missing); }
            }
            catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
            {
                problems.Add($"Device {address}'s {card} has no ROMs: {exception.Message}");
            }
        }

        return problems;
    }

    // retro/media, as the VIC-20's: the Datasette's keys and tape, by device cassette, and the drives' disks, by device
    // disk8 to disk11.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string id = args.String("device") ?? "cassette";
        IDevice device = _machine.Devices.FirstOrDefault(candidate => candidate.Id == id)
            ?? throw new ArgumentException("device must be cassette or a disk drive the 64 has, such as disk8.");

        // As retro/device does: the host saves and reverts, and keeps a changed disk or tape that leaves for Undo.
        if (MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with)) is { } answer)
        {
            return answer;
        }

        DeviceAction(device, action, args);
        return MediaState();
    }

    private JsonObject MediaState() => new JsonObject
    {
        ["cassette"] = Vic20DebugTarget.Cassette(_machine.Bus.Cassette),
        ["disks"] = Vic20DebugTarget.DiskState(_machine.Disks)
    };
}
