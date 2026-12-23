// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class AltoDebugTarget
{
    /// <summary>
    ///  Launches the Alto, an Alto II XM or an Alto I, its microcode built from the SDK's source, with the launch's
    ///  disk packs in its drives, booted as the boot button boots it.
    /// </summary>
    /// <param name="args">
    ///  The launch: <c>model</c>: <c>alto2</c>, the Alto II XM, which is the default, or <c>alto1</c>, the Alto I,
    ///  with 64K words of memory and only the <c>1kRom</c> control store; <c>disks</c>, up to two Diablo pack images
    ///  (Alto <c>.dsk</c> files, as ContrAlto and Salto write them), the first in drive 0; <c>diabloModel</c>, the
    ///  Diablo drives' model: <c>31</c>, two drives, or <c>44</c>, one drive whose removable pack is drive 0 and fixed
    ///  pack drive 1. Without it, or with <c>auto</c>, the drives are the model their packs are for, and 31 before any
    ///  pack goes in; <c>controlStore</c>: <c>2kRom</c>, ROM0, ROM1 and 1K of RAM, which is the Alto II's default,
    ///  <c>1kRom</c>, ROM0 and 1K of RAM, or <c>3kRam</c>, ROM0 and 3K of RAM; <c>ethernet</c>, the Ethernet board and
    ///  what its cable reaches: <c>none</c>, no board, which is the default, <c>computer</c>, the Altos on this
    ///  computer that say the same, or <c>network</c>, those on the local network that do; <c>hostAddress</c>, the
    ///  board's address, 1 to 254, or a random one without it; <c>hardDisks</c>, Trident pack images (<c>.dsk80</c> or
    ///  <c>.dsk300</c>) by drive number; <c>tridentDrives</c>, the Trident drives, 0 to 8, or as many as
    ///  <c>hardDisks</c> has without it; <c>doverPrinter</c>, whether the machine has the Orbit with a Dover laser
    ///  printer, which it doesn't without it; <c>musicHardware</c>, whether it has the digital-to-analog converter and
    ///  organ keyboard that the Smalltalk-72 music system plays with, which it doesn't without it; <c>sound</c>, with
    ///  them, whether they are heard: <c>speaker</c>, the default, or <c>off</c>; and <c>bootKeys</c>, the keys held while the boot button is pressed,
    ///  here and at a reset, with spaces between them: <c>BS</c>, <c>LF</c>, <c>TOP</c> (the blank key right of BS),
    ///  <c>MIDDLE</c> (the one right of RETURN), or the character a key but the space bar types without SHIFT. They
    ///  pick what it boots from, which is drive 0's pack without any.
    /// </param>
    /// <param name="connects">
    ///  Whether the Ethernet's cable is connected; a machine that is off doesn't open the network.
    /// </param>
    /// <returns>The target.</returns>
    /// <exception cref="ArgumentException">
    ///  There are more images than drives, one is not a pack image or is the other model's, or <c>model</c>,
    ///  <c>diabloModel</c>, <c>controlStore</c>, <c>ethernet</c>, <c>hostAddress</c>, <c>tridentDrives</c>,
    ///  <c>bootKeys</c> or, with the music hardware, <c>sound</c> has none of its values, or the network can't be
    ///  opened.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   What the machine writes to a pack stays in memory until a save (the Drives view's Save) writes it back to its
    ///   file.
    ///  </para>
    /// </remarks>
    internal static AltoDebugTarget Launch(JsonObject args, bool connects = true)
    {
        string?[] disks = args.ImagePaths("disks", "diags.dsk");
        string?[] packs = args.ImagePaths("hardDisks", "work.dsk80");
        int tridentDrives = TridentDrives(args, packs.Length);
        bool? network = Network(args);
        AltoModel model = Model(args);
        AltoMachine machine = new(
            diskModel: DiskModel(args),
            controlStore: ControlStore(args, model),
            hostAddress: network is null ? null : HostAddress(args),
            tridentDrives: tridentDrives,
            doverPrinter: args.Bool("doverPrinter") ?? false,
            model: model,
            musicHardware: args.Bool("musicHardware") ?? false)
        {
            BootKeys = BootKeys(args)
        };

        if (disks.Length > machine.Disk.Drives.Length)
        {
            throw new ArgumentException("The Alto holds two disk packs: disks takes at most two images.");
        }

        AltoDebugTarget target = new(machine);
        if (machine.Audio is not null)
        {
            target.SetSound(args.String("sound") ?? "speaker");
        }

        Load("disks", disks, (number, path) => Insert(machine.Disk.Drives[number], path));
        if (machine.Trident is { } trident)
        {
            Load("hardDisks", packs, (number, path) => Insert(trident.Drives[number], path));
        }

        if (connects && network is { } reachesNetwork)
        {
            target.Connect(reachesNetwork);
        }

        machine.Boot();
        return target;
    }

    private static void Load(string option, string?[] paths, Action<int, string> insert)
    {
        for (int number = 0; number < paths.Length; number++)
        {
            if (paths[number] is { } path)
            {
                try
                {
                    insert(number, path);
                }
                catch (ArgumentException e)
                {
                    throw new ArgumentException($"{option}[{number}]: {e.Message}", e);
                }
            }
        }
    }

    private static int TridentDrives(JsonObject args, int packs)
    {
        int drives = args.Int("tridentDrives") ?? packs;
        if (drives is < 0 or > TridentController.MostDrives)
        {
            throw new ArgumentException($"tridentDrives is 0 to {TridentController.MostDrives}, not {drives}.");
        }

        return packs <= drives
            ? drives
            : throw new ArgumentException($"hardDisks has {packs} images, for {drives} Trident drives.");
    }

    private static AltoKey[] BootKeys(JsonObject args)
    {
        string[] names = (args.String("bootKeys") ?? "").Split(' ', StringSplitOptions.RemoveEmptyEntries);
        AltoKey[] keys = new AltoKey[names.Length];
        for (int index = 0; index < names.Length; index++)
        {
            AltoKey? named = names[index].ToUpperInvariant() switch
            {
                "BS" => AltoKey.Backspace,
                "LF" => AltoKey.LineFeed,
                "TOP" => AltoKey.BlankTop,
                "MIDDLE" => AltoKey.BlankMiddle,
                [char character] when AltoKeyboard.TryGetKey(character, out AltoKey key) => key,
                _ => null
            };

            keys[index] = named ?? throw new ArgumentException(
                $"bootKeys has BS, LF, TOP, MIDDLE or characters that keys type without SHIFT, with spaces between them, not \"{names[index]}\".");
        }

        return keys;
    }

    // Whether the Ethernet reaches the local network, or null for no board.
    private static bool? Network(JsonObject args) => args.String("ethernet") switch
    {
        null or "none" => null,
        "computer" => false,
        "network" => true,
        { } other =>
            throw new ArgumentException($"ethernet is \"none\", \"computer\" or \"network\", not \"{other}\".")
    };

    private static int HostAddress(JsonObject args) => args.Int("hostAddress") switch
    {
        null => Random.Shared.Next(1, AltoEthernet.BootHost),
        >= 1 and < AltoEthernet.BootHost and { } address => address,
        { } other => throw new ArgumentException($"hostAddress is 1 to 254, not {other}.")
    };

    // The drives' model, or null for the packs'.
    private static DiabloModel? DiskModel(JsonObject args) => args.String("diabloModel") switch
    {
        "31" => DiabloModel.Model31,
        "44" => DiabloModel.Model44,
        null or "auto" => null,
        { } other => throw new ArgumentException($"diabloModel is \"auto\", \"31\" or \"44\", not \"{other}\".")
    };

    private static AltoModel Model(JsonObject args) => args.String("model") switch
    {
        null or "alto2" => AltoModel.AltoII,
        "alto1" => AltoModel.AltoI,
        { } other => throw new ArgumentException($"model is \"alto2\" or \"alto1\", not \"{other}\".")
    };

    // The control store, or null for the model's own.
    private static AltoControlStoreConfiguration? ControlStore(JsonObject args, AltoModel model) =>
        args.String("controlStore") switch
        {
            null => null,
            not "1kRom" when model == AltoModel.AltoI =>
                throw new ArgumentException("controlStore is \"1kRom\" on the Alto I: it has 1K of ROM and 1K of RAM."),
            "2kRom" => AltoControlStoreConfiguration.TwoKRom,
            "1kRom" => AltoControlStoreConfiguration.OneKRam,
            "3kRam" => AltoControlStoreConfiguration.ThreeKRam,
            { } other =>
                throw new ArgumentException($"controlStore is \"2kRom\", \"1kRom\" or \"3kRam\", not \"{other}\".")
        };
}
