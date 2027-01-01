// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Tandy1000DebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's tandy1000-roms assets go.
    private const string RomVariable = "RETROCORE_TANDY1000_ROMS";
    private const string RomFolder = "tandy1000-roms/extract";

    // The dumps by MAME's names. Its two names for the character generator are the same bytes.
    private const string Set1000 = "t1000";
    private const string SetSx = "t1000sx";
    private const string Bios1000 = "v010100.f0";
    private const string BiosSx = "8040328.u41";
    private const string Characters1000 = "video-array.chr";
    private const string CharactersSx = "bigblue.chr";

    // The hard disk card's BIOS, by MAME's name, and its folder in the plans repository's assets.
    private const string CardFolder = "wd1002s-wx2";
    private const string CardBios = "wdbios.rom";

    private const string Model1000 = "1000";
    private const string ModelSx = "1000sx";

    private const int DefaultKilobytes = 640;
    private const int KilobyteStep = 128;

    // The fewest cylinders that a 40-track drive, which reaches cylinder 41, can't read.
    private const int PastFortyTracks = 43;

    /// <summary>
    ///  Builds a Tandy 1000 from a launch's arguments: the <c>model</c>, <c>1000</c> (the default) or <c>1000sx</c>, its
    ///  ROMs, the memory in <c>ramKilobytes</c>, <c>128</c> to <c>640</c> (the default) in steps of 128, the
    ///  <c>floppyDrives</c>, one or two of <c>360</c>, a 5¼-inch drive, and <c>720</c>, a 3½-inch one, with a comma
    ///  between, or <c>auto</c> (the default), two that read the launch's disks, the disks in <c>disks</c>, for drives A
    ///  and B, the <c>hardDiskCard</c>, false unless said or <c>hardDisks</c> has images for its two drives, with
    ///  <c>fastDisk</c> false to run all of them at their own speed, a <c>printer</c>, what is on the
    ///  <c>serialPort</c>, <c>file</c> (the default) or <c>mouse</c>, the <c>soundCard</c>, <c>none</c> (the default)
    ///  or <c>adlib</c>, the <c>midiCard</c>, <c>none</c> (the default) or <c>mpu401</c>, and its
    ///  <c>midiOut</c>, as the PC's, the SX's <c>displayAdapter</c>, <c>tandy</c> (the default), its own video, or <c>vga</c>, a VGA
    ///  in a slot with its <c>vgaMonitor</c>, <c>color</c> (the default) or <c>monochrome</c>, the <c>sound</c>,
    ///  <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are the BIOS and the character generator of MAME's <c>t1000</c> or <c>t1000sx</c> set, in
    ///   <c>romDirectory</c>, <c>RETROCORE_TANDY1000_ROMS</c> or the cache's <c>tandy1000-roms/extract</c> folder, or in
    ///   the set's folder of it. The hard disk card's is <c>wdbios.rom</c>, there or in the <c>wd1002s-wx2</c> folder,
    ///   and the VGA's is <c>ibm-vga.bin</c>, there or in the <c>ibm_vga</c> folder.
    ///   Without them, or with <c>roms: sdk</c>, the machine runs the SDK's build of the same ROMs, from <c>sdkRoms</c>,
    ///   else beside the host.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">
    ///  An argument is wrong, or a dump is missing that <c>roms</c> calls for.
    /// </exception>
    internal static Tandy1000DebugTarget Launch(JsonObject args)
    {
        Tandy1000Model model = ModelOf(args);
        int kilobytes = args.Int("ramKilobytes") ?? DefaultKilobytes;
        if (kilobytes is < KilobyteStep or > DefaultKilobytes || kilobytes % KilobyteStep != 0)
        {
            throw new ArgumentException($"ramKilobytes is 128, 256, 384, 512 or 640, not {kilobytes}.");
        }

        string?[] disks = args.ImagePaths("disks", "MS-DOS.img");
        Upd765DriveKind[] drives = DrivesOf(args.String("floppyDrives"), disks);
        if (disks.Length > drives.Length)
        {
            throw new ArgumentException($"There are {disks.Length} disks for {drives.Length} floppy drives.");
        }

        string?[] hardDisks = args.ImagePaths("hardDisks", "Hard Disk.img");
        if (model == Tandy1000Model.Tandy1000 && kilobytes == KilobyteStep && HasCard(args))
        {
            throw new ArgumentException(
                "The hard disk card needs DMA, which a Tandy 1000 has with more than 128 KB: set ramKilobytes to 256 or more.");
        }

        VgaMonitor? vgaMonitor = HasVga(args, model) ? PcLaunch.VgaMonitorOf(args) : null;
        Tandy1000Serial serial = PcLaunch.HasMouse(args) ? Tandy1000Serial.Mouse : Tandy1000Serial.Line;
        Tandy1000Machine machine = new(
            Roms(args, model),
            model,
            kilobytes * 1024,
            serial,
            PcLaunch.SoundCardOf(args),
            vgaMonitor,
            PcLaunch.HasMidiCard(args),
            drives);

        Tandy1000DebugTarget target = new(machine) { FastDisk = args.Bool("fastDisk") ?? true };
        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } disk) { FloppyMedia.Insert(machine.Drives[index], disk, FloppyFamily.Pc); }
        }

        IReadOnlyList<XtFixedDisk> places = machine.Bus.FixedDisks?.Drives ?? [];
        if (hardDisks.Length > places.Count)
        {
            throw new ArgumentException(
                $"The Tandy 1000's hard disk card takes {places.Count} hard disks, not {hardDisks.Length}.");
        }

        for (int index = 0; index < hardDisks.Length; index++)
        {
            if (hardDisks[index] is { } disk) { HardDiskMedia.Insert(places[index], disk); }
        }

        LaunchPrinter.Connect(args, machine.Bus.PrinterPort);
        target.MidiOut = PcLaunch.ConnectMidi(args, machine.Bus.Midi, machine);
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  What a launch's ROMs lack, or <see langword="null"/> when they are there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            Roms(args, ModelOf(args));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    // Images for the card's drives bring it, unless the launch says that it isn't there.
    private static bool HasCard(JsonObject args)
    {
        bool hasDisks = args.Array("hardDisks") is { Count: > 0 };
        bool hasCard = args.Bool("hardDiskCard") ?? hasDisks;
        return hasCard || !hasDisks
            ? hasCard
            : throw new ArgumentException("hardDisks needs the hard disk card, which hardDiskCard false leaves out.");
    }

    private static bool HasVga(JsonObject args, Tandy1000Model model) => args.String("displayAdapter") switch
    {
        null or "" or "tandy" => false,
        "vga" when model == Tandy1000Model.Tandy1000Sx => true,
        "vga" => throw new ArgumentException(
            "The first Tandy 1000's BIOS doesn't start a VGA's: displayAdapter vga needs model 1000sx."),
        string other => throw new ArgumentException($"displayAdapter must be tandy or vga, not {other}.")
    };

    private static Tandy1000Model ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or Model1000 => Tandy1000Model.Tandy1000,
        ModelSx => Tandy1000Model.Tandy1000Sx,
        string other => throw new ArgumentException($"model must be {Model1000} or {ModelSx}, not {other}.")
    };

    private static Upd765DriveKind[] DrivesOf(string? given, string?[] disks)
    {
        Upd765DriveKind forty = new(LastCylinder: 41);
        Upd765DriveKind eighty = new(LastCylinder: 81);
        if (given is null or "" or "auto")
        {
            return [For(disks.ElementAtOrDefault(0)), For(disks.ElementAtOrDefault(1))];
        }

        string[] names = given.Split(',', StringSplitOptions.TrimEntries);
        if (names.Length > 2)
        {
            throw new ArgumentException($"floppyDrives is one or two drives, not {names.Length}.");
        }

        return [.. names.Select(Named)];

        Upd765DriveKind Named(string name) => name switch
        {
            "360" => forty,
            "720" => eighty,
            _ => throw new ArgumentException($"A floppy drive is 360 or 720, not \"{name}\".")
        };

        Upd765DriveKind For(string? disk) =>
            disk is not null && FloppyMedia.Cylinders(disk, FloppyFamily.Pc) >= PastFortyTracks ? eighty : forty;
    }

    private static Tandy1000Roms Roms(JsonObject args, Tandy1000Model model)
    {
        bool isSx = model == Tandy1000Model.Tandy1000Sx;
        string set = isSx ? SetSx : Set1000;
        string bios = isSx ? BiosSx : Bios1000;
        string characters = isSx ? CharactersSx : Characters1000;
        bool hasCard = HasCard(args);
        bool hasVga = HasVga(args, model);
        (string vgaSet, string vgaBios) = PcLaunch.CardOf(PcAdapter.Vga);
        string cardNeeds = (hasCard ? $", and {CardBios}, the hard disk card's BIOS" : "")
            + (hasVga ? $", and {vgaBios}, the VGA's BIOS" : "");

        (Tandy1000Roms roms, _) = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(
                () => new Tandy1000Roms(
                    Chip(directory, bios),
                    Chip(directory, characters),
                    hasCard ? Chip(directory, CardBios) : [],
                    hasVga ? File.ReadAllBytes(PcLaunch.Chip(directory, vgaSet, vgaBios)) : []),
                $"MAME's {set} set unzipped, in its folder or alone{cardNeeds}"),
            () => Tandy1000SdkModules.Build(args.FullPath("sdkRoms"), model, hasCard, hasVga));

        return roms;

        byte[] Chip(string directory, string name) => File.ReadAllBytes(
            Trs80Model3DebugTarget.Find(directory, [set, CardFolder], name) ?? Path.Join(directory, name));
    }

    /// <summary>
    ///  Gets the seconds that <see cref="Boot"/> takes to get past the BIOS's tests, to where the timer interrupts and it
    ///  looks for a disk: eight and a half on the 1000 SX with 640 KB, the longest, and with the hard disk card, whose
    ///  BIOS waits for its drives, 15.6, or 37.9 when the first isn't there. A VGA's BIOS takes one and a half more.
    /// </summary>
    internal double ReadySeconds => (_machine.Vga is null ? 0 : 1.6) + _machine.Bus.FixedDisks switch
    {
        null => 9,
        { Drives: [{ IsConnected: true }, ..] } => 16,
        _ => 38
    };

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the BIOS sets up its vectors and the screen.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It leaves the memory test out, which takes 15 seconds with 640 KB: the program goes on from the test's start to
    ///   the code after it, which clears the memory. The 1000 SX's BIOS goes there itself after Ctrl+Alt+Del, and the
    ///   1000's always tests.
    ///  </para>
    /// </remarks>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        if (seconds <= 0) { return; }
        ulong end = _machine.Bus.Dots + (ulong)(seconds * MachineHertz);
        PassMemoryTest(end);
        _machine.RunTo(end);
        while (!_machine.Processor.IsInstructionBoundary && !_machine.Processor.IsHalted) { _machine.StepCycle(); }
        Stepper.Forget();
    }

    /// <summary>
    ///  Runs the machine from power-on past its BIOS's memory test, which it leaves out as <see cref="Boot"/> does.
    /// </summary>
    internal void PassMemoryTest() => PassMemoryTest(_machine.Bus.Dots + (ulong)(ReadySeconds * MachineHertz));

    private void PassMemoryTest(ulong end)
    {
        (uint test, uint after) = IsSx ? (0xF_CA02u, 0xF_CABCu) : (0xF_CAAAu, 0xF_CB19u);

        // MOV CX,5A5Ah, the test's pattern.
        if (Peek(test) != 0xB9 || Peek(test + 1) != 0x5A || Peek(test + 2) != 0x5A) { return; }
        while (_machine.Bus.Dots < end)
        {
            if (IsInstructionBoundary && ProgramCounter == test)
            {
                ProgramCounter = after;
                return;
            }

            _machine.StepCycle();
        }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (XtFixedDisk disk, _) when HardDiskMedia.Act(disk, action, args):
                break;
            case (FloppyDrive drive, "insert"):
                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                FloppyMedia.Insert(drive, path, FloppyFamily.Pc);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // retro/media: inserts, ejects, saves, reverts and undoes the disk in drive 0, A, or 1, B, or a hard disk.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        IReadOnlyList<IDevice> devices = args.String("device") switch
        {
            "disk" => _machine.Drives,
            "hardDisk" when _machine.Bus.FixedDisks is { } card => card.Drives,
            _ => throw new ArgumentException(
                $"device must be disk{(_machine.Bus.FixedDisks is null ? "" : " or hardDisk")}; actions include insert, "
                    + "eject, writeProtect, save, revert and undo.")
        };

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= devices.Count)
        {
            throw new ArgumentException($"There is no drive {number}.");
        }

        // The host keeps a changed disk for Undo only after the machine has acted.
        IDevice device = devices[number];
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState()
    {
        JsonObject state = new()
        {
            ["disks"] = _machine.Drives.Select(drive => new JsonObject
            {
                ["drive"] = drive.Drive,
                ["path"] = drive.Media?.Label,
                ["mounted"] = drive.Disk is not null,
                ["cylinder"] = drive.Head.Track,
                ["selected"] = drive.Head.Selected
            }).ToJsonArray()
        };

        if (_machine.Bus.FixedDisks is { } card) { state["hardDisks"] = HardDiskMedia.State(card.Drives); }
        return state;
    }
}
