// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class CocoDebugTarget
{
    /// <summary>
    ///  A launch's <c>multiPak</c>: what each of the Multi-Pak's four slots holds, and its switch.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>{ "slots": [slot 1, slot 2, slot 3, slot 4], "switch": 1-4 }</c>. A slot is null (empty),
    ///   <c>"diskController"</c>, <c>"rs232Pak"</c>, a ROM pack image's path, or <c>{ "path": ..., "autostart": ... }</c>;
    ///   <c>slots</c> may be shorter than four, the rest empty. <c>switch</c> defaults to 4, the disk controller's slot
    ///   in the owner's manual. The disk controller takes <c>diskBasic</c> and <c>disks</c> as without a Multi-Pak; a
    ///   pack's <c>autostart</c> defaults to the launch's, else true. <c>cartridge</c>, <c>diskController</c> and
    ///   <c>rs232Pak</c> do not go with it.
    ///  </para>
    /// </remarks>
    private sealed class MultiPakLayout
    {
        /// <summary>
        ///  A slot's value for the disk controller.
        /// </summary>
        internal const string DiskController = "diskController";

        /// <summary>
        ///  A slot's value for the RS-232 Pak.
        /// </summary>
        internal const string Rs232Pak = "rs232Pak";

        // A ROM pack's kind.
        private const string Pack = "pack";

        // Each slot's pak: its kind, and for a ROM pack its image and whether it starts itself; null when empty.
        private readonly (string Kind, string? Path, bool Autostart)?[] _slots;
        private readonly int _switch;

        private MultiPakLayout((string Kind, string? Path, bool Autostart)?[] slots, int switchSlot)
        {
            _slots = slots;
            _switch = switchSlot;
        }

        /// <summary>
        ///  Reads a launch's <c>multiPak</c>.
        /// </summary>
        /// <param name="args">The launch's arguments.</param>
        /// <returns>The layout, or null when the launch has none.</returns>
        /// <exception cref="ArgumentException">It is malformed, or given with an option it replaces.</exception>
        internal static MultiPakLayout? Parse(JsonObject args)
        {
            JsonObject multiPak;
            switch (args["multiPak"])
            {
                case null:
                    return null;
                case JsonValue value when value.GetValueKind() == JsonValueKind.Null:
                    return null;
                case JsonObject given:
                    multiPak = given;
                    break;
                default:
                    throw new ArgumentException("multiPak must be an object: { \"slots\": [...], \"switch\": 1-4 }.");
            }

            foreach (string replaced in (string[])["cartridge", DiskController, Rs232Pak])
            {
                if (args[replaced] is not null)
                {
                    throw new ArgumentException($"{replaced} does not go with multiPak; put it in one of multiPak's slots.");
                }
            }

            int switchSlot = multiPak.Int("switch") ?? CocoMultiPak.SlotCount;
            if (switchSlot is < 1 or > CocoMultiPak.SlotCount)
            {
                throw new ArgumentException("multiPak's switch must be 1 to 4.");
            }

            JsonArray list = multiPak.Array("slots")
                ?? throw new ArgumentException("multiPak needs slots: a list of what slots 1 to 4 hold.");

            if (list.Count > CocoMultiPak.SlotCount) { throw new ArgumentException("multiPak has four slots."); }
            bool autostart = args.Bool("autostart") ?? true;
            (string Kind, string? Path, bool Autostart)?[] slots = new (string, string?, bool)?[CocoMultiPak.SlotCount];
            for (int index = 0; index < list.Count; index++)
            {
                slots[index] = list[index] switch
                {
                    null => null,
                    JsonValue entry when entry.GetValueKind() == JsonValueKind.Null => null,
                    JsonValue entry when entry.GetValueKind() == JsonValueKind.String => entry.GetValue<string>() switch
                    {
                        DiskController => (DiskController, null, false),
                        Rs232Pak => (Rs232Pak, null, false),
                        string path => (Pack, path, autostart)
                    },
                    JsonObject pack when pack.String("path") is { } path => (Pack, path, pack.Bool("autostart") ?? autostart),
                    _ => throw new ArgumentException(
                        $"multiPak's slot {index + 1} must be null, \"diskController\", \"rs232Pak\", a ROM pack's path, or "
                            + "{ \"path\": ..., \"autostart\": ... }.")
                };
            }

            foreach (string kind in (string[])[DiskController, Rs232Pak])
            {
                if (slots.Count(slot => slot?.Kind == kind) > 1)
                {
                    throw new ArgumentException($"multiPak takes one {kind}.");
                }
            }

            return new(slots, switchSlot);
        }

        /// <summary>
        ///  Gets whether a slot holds a kind of pak.
        /// </summary>
        /// <param name="kind"><see cref="DiskController"/> or <see cref="Rs232Pak"/>.</param>
        /// <returns>Whether one does.</returns>
        internal bool Has(string kind) => _slots.Any(slot => slot?.Kind == kind);

        /// <summary>
        ///  Builds the Multi-Pak, reading the ROM packs' images.
        /// </summary>
        /// <param name="disk">The disk controller, when a slot holds it.</param>
        /// <param name="rs232">The RS-232 Pak, when a slot holds it.</param>
        /// <returns>The Multi-Pak.</returns>
        internal CocoMultiPak Build(CocoDiskController? disk, CocoRs232Pak? rs232)
        {
            CocoMultiPak multiPak = new(_switch);
            for (int index = 0; index < _slots.Length; index++)
            {
                if (_slots[index] is not { } slot) { continue; }
                CocoPak? pak = slot.Kind switch
                {
                    DiskController => disk,
                    Rs232Pak => rs232,
                    _ => new CocoCartridge(File.ReadAllBytes(Path.GetFullPath(slot.Path ?? "")), slot.Autostart)
                };

                multiPak.Fit(index + 1, pak);
            }

            return multiPak;
        }

        /// <summary>
        ///  Describes the ROM packs the launch fitted, by their physical slots.
        /// </summary>
        /// <param name="machine">The machine with the Multi-Pak.</param>
        internal void Mounts(CocoMachine machine)
        {
            CocoMultiPak multiPak = machine.Bus.MultiPak ?? throw new InvalidOperationException("The Multi-Pak is not installed.");
            for (int index = 0; index < _slots.Length; index++)
            {
                if (_slots[index] is not
                {
                    Kind: Pack, Path: { } path
                } || multiPak.Slots[index] is not CocoCartridge pack)
                {
                    continue;
                }

                string full = Path.GetFullPath(path);
                machine.CartridgeSlots.MountAtLaunch(index + 1,
                    new(pack, full, MediaActions.CartridgeFormat(full), "ROM pack", full, MediaActions.CartridgeHash(pack.Bytes)));
            }
        }
    }
}
