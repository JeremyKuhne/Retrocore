// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Devices;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <content>
///  The cards in the slots: the rows that Add Card and Remove Card act on, and the cards a saved machine keeps.
/// </content>
internal sealed partial class Apple2gsDebugTarget
{
    private const int LastSlot = 7;
    private const string EmptySlot = "empty";
    private const string MockingboardCard = "mockingboard";
    private const string ProFileCard = "proFile";
    private const string BlockControllerCard = "blockController";
    private const string DiskIICard = "diskII";
    private const string SuperDriveCard = "superDrive";

    // The most of the machine's time that a second machine takes to write the standard settings in its battery RAM.
    private const int SettingsSeconds = 5;

    // The firmware takes the settings from the battery RAM only as the power comes on [2 App. G]; a reset starts the
    // machine again with those it has.
    private const string SettingNote =
        "Going in, it sets the slot to Your Card in the Control Panel's settings, which the firmware reads as the power comes "
            + "on: a slot that was a card's at the last start uses it at once, and another waits for the next start.";

    // The sectors a track has with each Disk II card's ROMs, by slot.
    private readonly Dictionary<int, int> _diskSectors = [];

    // The 3.5 controller's EPROM, built from the SDK's source the first time a card needs it.
    private byte[]? _superDriveRom;

    // The Super Serial Card's ROM, the same way.
    private byte[]? _superSerialRom;

    // The SDK's firmware for the Grappler+, the same way.
    private byte[]? _grapplerRom;

    // The SCSI card's ROM, the same way.
    private byte[]? _scsiRom;

    // Builds another machine with this one's ROMs, or null when the target has none to build it from.
    private Func<Apple2gsMachine>? _another;

    private Apple2gsSlots Slots => _machine.Bus.MegaII.Slots;

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args)
    {
        int slot = id is ['s', 'l', 'o', 't', >= '1' and <= '7' and var digit] ? digit - '0' : 0;
        switch (action)
        {
            case "addDiskII" when Slots.IsFree(slot):
                int sectors = args.Int("sectors") ?? 16;
                if (sectors is not (13 or 16)) { throw new ArgumentException("sectors must be 16 or 13."); }
                Slots.InstallDiskII(slot, SdkModules.BuildDiskII(sectors));
                _diskSectors[slot] = sectors;
                break;
            case "addMockingboard" when Slots.IsFree(slot):
                Slots.InstallMockingboard(slot);
                break;
            case "addProFile" when Slots.IsFree(slot):
                Slots.InstallProFile(slot);
                break;
            case "addSuperDrive" when Slots.IsFree(slot):
                _superDriveRom ??= SdkModules.AssembleSuperDrive().Sections[0].Bytes.ToArray();
                Slots.InstallSuperDrive(slot, _superDriveRom);
                break;
            case SuperSerialCards.Add or SuperSerialCards.AddWithImageWriter or SuperSerialCards.AddWithImageWriter2
                when Slots.IsFree(slot):
                SuperSerialSwitches switches = SuperSerialCards.Switches(slot, action, args);
                _superSerialRom ??= SdkModules.AssembleSuperSerial().Sections[0].Bytes.ToArray();
                Slots.InstallSuperSerial(
                    slot,
                    _superSerialRom,
                    switches,
                    SuperSerialCards.ImageWriterOn(action));

                break;
            case "setSetting" when slot != 0 && Slots.CardIn(slot) is Apple2SuperSerialCard serial:
                SuperSerialCards.Set(serial, args);
                return;
            case LaunchPrinter.Set when slot != 0 && Slots.CardIn(slot) is Apple2SuperSerialCard serial:
                _superSerialRom ??= SdkModules.AssembleSuperSerial().Sections[0].Bytes.ToArray();
                SuperSerialCards.SetPrinter(serial, args, (kept, imageWriter) =>
                {
                    Slots.Remove(slot);
                    Slots.InstallSuperSerial(slot, _superSerialRom, kept, imageWriter);
                });

                return;
            case GrapplerCards.Add when Slots.IsFree(slot):
                GrapplerPrinter printer = GrapplerCards.Printer(args);
                Action<ParallelPort>? connect = GrapplerCards.Connector(args);
                byte[] grapplerRom = GrapplerCards.Dump(args)
                    ?? (_grapplerRom ??= SdkModules.GrapplerRom(SdkModules.AssembleGrappler()));

                Slots.InstallGrappler(slot, grapplerRom, printer, connect).SevenBits = args.Bool("sevenBits") ?? false;
                break;
            case "setSetting" when slot != 0 && Slots.CardIn(slot) is Apple2GrapplerCard grappler:
                GrapplerCards.Set(grappler, args);
                return;
            case LaunchPrinter.Set when slot != 0 && Slots.CardIn(slot) is Apple2GrapplerCard grappler:
                GrapplerCards.SetPrinter(grappler, args, (kept, kind, connected) =>
                {
                    Slots.Remove(slot);
                    return Slots.InstallGrappler(slot, kept, kind, connected);
                });

                return;
            case ScsiCards.Add when Slots.IsFree(slot):
                byte[] scsiRom = ScsiCards.Dump(args) ?? (_scsiRom ??= SdkModules.ScsiRom(SdkModules.AssembleScsi()));
                Slots.InstallScsi(slot, scsiRom, ScsiCards.Places(args));
                break;
            case "removeCard" when slot != 0 && CardIn(slot) is not (EmptySlot or BlockControllerCard):
                Slots.Remove(slot);
                _diskSectors.Remove(slot);
                SetSlot(slot, card: slot == LastSlot);
                return;
            default:
                throw new ArgumentException($"The {id} hardware does not support {action}.");
        }

        SetSlot(slot, card: true);
    }

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public override JsonObject? Cards()
    {
        JsonObject cards = [];
        for (int slot = 1; slot <= LastSlot; slot++) { cards[$"{slot}"] = CardIn(slot); }
        return cards;
    }

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public override IEnumerable<string> RestoreCards(JsonObject cards)
    {
        List<string> problems = [];
        foreach ((string key, JsonNode? node) in cards)
        {
            string? card = node?.GetValueKind() == JsonValueKind.String ? node.GetValue<string>() : null;
            string? action = card switch
            {
                MockingboardCard => "addMockingboard",
                ProFileCard => "addProFile",
                SuperDriveCard => "addSuperDrive",
                SuperSerialCards.Saved => SuperSerialCards.Add,
                SuperSerialCards.SavedWithImageWriter => SuperSerialCards.AddWithImageWriter,
                SuperSerialCards.SavedWithImageWriter2 => SuperSerialCards.AddWithImageWriter2,
                not null when GrapplerCards.Restored(card) is not null => GrapplerCards.Add,
                ScsiCards.Saved => ScsiCards.Add,
                DiskIICard + "16" or DiskIICard + "13" => "addDiskII",
                EmptySlot or BlockControllerCard => "",
                _ => null
            };

            if (!int.TryParse(key, out int slot) || slot is < 1 or > LastSlot || action is null)
            {
                problems.Add($"Slot {key} cannot take the saved card '{node}'.");
                continue;
            }

            // The Retrocore Block Controller is the launch's to give.
            string current = CardIn(slot);
            if (card == current || BlockControllerCard == current || BlockControllerCard == card) { continue; }
            string id = $"slot{slot}";
            if (current != EmptySlot) { HardwareAction(id, "removeCard", []); }
            if (action.Length == 0) { continue; }
            JsonObject args = GrapplerCards.Restored(card)
                ?? new JsonObject { ["sectors"] = card == DiskIICard + "13" ? 13 : 16 };

            try { HardwareAction(id, action, args); }
            catch (ArgumentException error) { problems.Add(error.Message); }
        }

        return problems;
    }

    // A slot's card, as Cards saves it.
    private string CardIn(int slot) => Slots.CardIn(slot) switch
    {
        null => EmptySlot,
        Mockingboard => MockingboardCard,
        Apple2ProFileCard => ProFileCard,
        Apple2SuperDriveCard => SuperDriveCard,
        Apple2SuperSerialCard card => SuperSerialCards.SavedName(card),
        Apple2GrapplerCard card => GrapplerCards.SavedName(card),
        Apple2ScsiCard => ScsiCards.Saved,
        RetrocoreBlockController => BlockControllerCard,
        _ => $"{DiskIICard}{_diskSectors[slot]}"
    };

    private HardwareRow SlotRow(int slot)
    {
        string id = $"slot{slot}";
        string label = $"Slot {slot}";
        return Slots.CardIn(slot) switch
        {
            null => HardwareRow.Empty(
                slot,
                "Add Card puts a Disk II controller, a Mockingboard, a ProFile card, a 3.5 controller, a Super Serial Card, "
                    + $"a Grappler+ or a SCSI card here, in place of {BuiltIn(slot)}.",
                free: true),
            RetrocoreBlockController storage => new(
                id,
                label,
                "Retrocore Block Controller",
                "A ProDOS disk of up to 65535 blocks, which the startup scan boots first.",
                [storage.Id]),
            Mockingboard => new(
                id,
                label,
                "Mockingboard",
                "Two 6522 VIAs and two AY-3-8910 sound chips, heard with the machine's own sound. The launch puts it in "
                    + $"slot 4 with mockingboard true; Remove Card takes it out. {SettingNote}",
                [],
                ["removeCard"]),
            Apple2ProFileCard card => new(
                id,
                label,
                "ProFile interface card",
                "Apple's ProFile hard disk as a ProDOS block device, through Retrocore's firmware for the card. Insert a "
                    + ".po, .hdv or .chd image of up to 65535 blocks. The launch's proFiles puts it in; Remove Card takes it "
                    + $"out. {SettingNote}",
                [card.Drive.Id],
                ["removeCard"]),
            Apple2SuperDriveCard card => new(
                id,
                label,
                "3.5 controller, Apple's firmware",
                "Apple's Apple II 3.5 Disk Controller Card, with Apple's firmware on its own 65C02 and two SuperDrives, which "
                    + "take 400K, 800K, 720K and 1440K disks. Remove Card takes it out and ejects its disks. "
                    + SettingNote,
                [.. card.Drives.Select(drive => drive.Id)],
                ["removeCard"]),
            Apple2SuperSerialCard card => SuperSerialCards.Row(card, SettingNote),
            Apple2GrapplerCard card => GrapplerCards.Row(card, SettingNote),
            Apple2ScsiCard card => ScsiCards.Row(card, SettingNote),
            _ => new(
                id,
                label,
                $"Disk II controller, {_diskSectors[slot]}-sector",
                "Two 5.25-inch drives on this card, besides the disk port's. Remove Card takes it out and ejects its "
                    + $"disks. {SettingNote}",
                [.. Slots.DevicesIn(slot).Select(drive => drive.Id)],
                ["removeCard"])
        };
    }

    // What answers in a slot that is not its card's.
    private static string BuiltIn(int slot) => slot switch
    {
        1 => "the printer port",
        2 => "the modem port",
        3 => "the 80-column text firmware",
        4 => "the mouse",
        5 => "the disk port's 3.5-inch drives",
        6 => "the disk port's 5.25-inch drives",
        _ => "AppleTalk"
    };

    // The launch's cards: the Mockingboard, the ProFiles with their images, the serial and printer cards, and the
    // SCSI cards with their disks.
    private void InstallLaunchCards(JsonObject args)
    {
        if (args.Bool("mockingboard") ?? false) { HardwareAction("slot4", "addMockingboard", []); }
        foreach ((int slot, string? image) in ProFileMedia.LaunchCards(args, "a free slot, 1 to 7"))
        {
            HardwareAction($"slot{slot}", "addProFile", []);
            if (image is null || Slots.CardIn(slot) is not Apple2ProFileCard card) { continue; }
            ProFileMedia.Insert(card.Drive, image);
        }

        foreach ((int slot, string action, JsonObject card) in SuperSerialCards.LaunchCards(args, "a free slot, 1 to 7"))
        {
            HardwareAction($"slot{slot}", action, card);
        }

        foreach ((int slot, JsonObject card) in GrapplerCards.LaunchCards(args))
        {
            HardwareAction($"slot{slot}", GrapplerCards.Add, card);
        }

        foreach ((int slot, JsonObject card) in ScsiCards.LaunchCards(args))
        {
            HardwareAction($"slot{slot}", ScsiCards.Add, card);
            if (Slots.CardIn(slot) is Apple2ScsiCard scsi) { ScsiCards.InsertDisks(scsi, card); }
        }
    }

    // Gives a slot to its card or to the built-in device in the Control Panel's settings. The battery RAM has none until
    // the firmware first starts, and it would write the standard ones over a change, so another machine writes those
    // first. ROMs that never write them leave the slots as they are.
    private void SetSlot(int slot, bool card)
    {
        if (!Apple2gsBatteryRam.IsValid(BatteryRam) && card) { WriteStandardSettings(); }
        if (Apple2gsBatteryRam.IsValid(BatteryRam)) { Apple2gsBatteryRam.SetSlot(BatteryRam, slot, card); }
    }

    /// <summary>
    ///  Writes the battery RAM to its file, when there is one, if a card that went in or came out has changed it: for a
    ///  machine that is off, which nothing else saves.
    /// </summary>
    /// <exception cref="IOException">The file could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal void SaveSlotSettings()
    {
        if (_batteryRam is { } file && File.Exists(file.Path)) { file.Save(BatteryRam, onlyChanged: true); }
    }

    private void WriteStandardSettings()
    {
        if (_another?.Invoke() is not { } another) { return; }
        ulong end = (ulong)(Clock.TicksPerSecond.Hertz * SettingsSeconds);
        ReadOnlySpan<byte> settings = another.Bus.MegaII.Vgc.RealTimeClock.Ram;
        while (!Apple2gsBatteryRam.IsValid(settings))
        {
            if (another.Bus.Clock.Now >= end) { return; }
            for (int i = 0; i < 10_000; i++) { another.StepCycle(); }
        }

        settings.CopyTo(BatteryRam);
    }
}
