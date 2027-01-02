// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;

namespace Retrocore.Hosting;

/// <summary>
///  Controls host pacing and records the requested policy for each kind of media.
/// </summary>
/// <param name="target">The machine with the media devices.</param>
internal sealed class MediaSpeedPolicy(IDebugTarget target)
{
    private MediaSpeed _tape = MediaSpeed.Fast;
    private MediaSpeed _disk = MediaSpeed.Fast;

    private readonly IDiskSkip? _diskSkip = target switch
    {
        C64DebugTarget c64 => new C64DiskSkip(c64),
        Vic20DebugTarget vic => new Vic20DiskSkip(vic),
        Apple2DebugTarget apple => new Apple2DiskSkip(new Apple2DiskHost(apple)),
        Apple3DebugTarget apple => new Apple2DiskSkip(new Apple3DiskHost(apple)),
        Apple2gsDebugTarget apple => new Apple2gsDiskSkip(apple),
        PetDebugTarget pet => new PetDiskSkip(pet),
        MacDebugTarget mac => new MacDiskSkip(mac),
        PcDebugTarget pc => new Upd765DiskSkip(pc, pc.Machine.Bus.Diskettes.Drives),
        AtDebugTarget at => new Upd765DiskSkip(at, at.Machine.Bus.Diskettes.Drives),
        PcjrDebugTarget { Machine.Bus.Diskette: { } diskette } pcjr => new Upd765DiskSkip(pcjr, diskette.Drives),
        Tandy1000DebugTarget tandy => new Upd765DiskSkip(tandy, tandy.Machine.Bus.Floppy),
        CpcDebugTarget { Machine.Bus.Disks: { } disks } cpc => new Upd765DiskSkip(cpc, disks),
        SpectrumDebugTarget { Machine.Bus.Disks: { } disks } spectrum => new Upd765DiskSkip(spectrum, disks),
        _ => null
    };

    // The last check of each PET Datasette's tape, kept until the tape changes, so neither the status sampling nor each
    // run batch decodes and rebuilds the tape again.
    private (CommodoreTape Tape, long Version, PetTapeSkip? Transfer)? _cassette1;
    private (CommodoreTape Tape, long Version, PetTapeSkip? Transfer)? _cassette2;
    private (ulong Active, ulong Observed)? _printPacing;
    private Dictionary<ISerialInput, int>? _serialPending;

    /// <summary>
    ///  Gets or sets whether printing and serial sends can unthrottle the machine.
    /// </summary>
    internal bool FastPrint
    {
        get;
        set
        {
            field = value;
            ClearPrintPacing();
        }
    }

    /// <summary>
    ///  Gets whether a printer or serial sender can use fast pacing.
    /// </summary>
    internal bool HasPrintOrSerial => target.Devices.Installed.Any(
        device => device is OutputDevice { Job: not null } or OutputDevice { Input: not null });

    /// <summary>
    ///  Gets whether current print and serial work calls for unthrottled execution.
    /// </summary>
    internal bool PrintingAccelerated
    {
        get
        {
            if (!FastPrint) { return false; }
            ulong now = target.MachineTicks;
            bool active = false;
            IReadOnlyList<IDevice> devices = target.Devices.Installed;
            for (int index = 0; index < devices.Count; index++)
            {
                if (devices[index] is not OutputDevice output) { continue; }
                active |= output.Job?.IsPrinting == true;
                if (output.Input is { } input)
                {
                    _serialPending ??= [];
                    int pending = input.Pending;
                    // Enqueuing bytes is not progress: the receiver may never take them.
                    active |= _serialPending.TryGetValue(input, out int previous) && pending < previous;
                    _serialPending[input] = pending;
                }
            }

            if (active)
            {
                _printPacing = (now, now);
                return true;
            }

            // Bridge pauses between printed lines or serial characters, but return to normal if the receiver stops.
            if (_printPacing is { } pacing && now >= pacing.Observed && now - pacing.Active < target.MachineHertz / 4)
            {
                _printPacing = (pacing.Active, now);
                return true;
            }

            _printPacing = null;
            return false;
        }
    }

    /// <summary>
    ///  Forgets pacing carried over from a print or serial operation.
    /// </summary>
    internal void ClearPrintPacing()
    {
        _printPacing = null;
        _serialPending?.Clear();
    }

    /// <summary>
    ///  Reads the explicit launch preference for print and serial pacing.
    /// </summary>
    /// <param name="configuration">The launch arguments.</param>
    /// <returns>Whether to run fast, or null if unspecified.</returns>
    internal static bool? LaunchPrintSpeed(JsonObject configuration) => configuration["printSpeed"] is not { } value
        ? null
        : Read(value) switch
        {
            MediaSpeed.Fast => true,
            MediaSpeed.Normal => false,
            _ => throw new ArgumentException("printSpeed must be normal or fast.")
        };

    /// <summary>
    ///  Gets whether the machine has a tape drive.
    /// </summary>
    internal bool HasTape => target.Devices.Installed.Any(device => device is ITapeDrive);

    /// <summary>
    ///  Gets whether the machine has a disk or block drive.
    /// </summary>
    internal bool HasDisk => target.Devices.Installed.Any(IsDisk);

    /// <summary>
    ///  Gets the requested tape speed.
    /// </summary>
    internal MediaSpeed Tape => _tape;

    /// <summary>
    ///  Gets the requested disk speed.
    /// </summary>
    internal MediaSpeed Disk => _disk;

    /// <summary>
    ///  Gets the requested speed for an image boot from tape or disk.
    /// </summary>
    /// <param name="tape">Whether the boot uses tape rather than disk.</param>
    /// <returns>The requested boot policy.</returns>
    internal MediaSpeed Boot(bool tape) => tape ? _tape : _disk;

    /// <summary>
    ///  Gets whether a drive, printer, or serial send calls for unthrottled execution.
    /// </summary>
    internal bool Accelerated => DriveAccelerated | PrintingAccelerated;

    /// <summary>
    ///  Gets whether current media work calls for unthrottled execution.
    /// </summary>
    internal bool DriveAccelerated
    {
        get
        {
            if (target.Accelerated) { return true; }
            if (_disk != MediaSpeed.Normal && target is AltairDebugTarget { ActiveDisk: not null }) { return true; }
            if (_tape == MediaSpeed.Normal && _disk == MediaSpeed.Normal) { return false; }
            IReadOnlyList<IDevice> devices = target.Devices.Installed;
            for (int i = 0; i < devices.Count; i++)
            {
                IDevice device = devices[i];
                if (device.Activity != DeviceActivity.Idle
                    && (device is ITapeDrive ? _tape is MediaSpeed.Fast or MediaSpeed.Skip
                        : IsDisk(device)
                            && target is not (AltairDebugTarget or SolDebugTarget)
                            && _disk is MediaSpeed.Fast or MediaSpeed.Skip))
                {
                    return true;
                }
            }

            return false;
        }
    }

    /// <summary>
    ///  Sets the requested speed for one media kind.
    /// </summary>
    /// <param name="tape">Whether to set tape rather than disk speed.</param>
    /// <param name="speed">The requested value.</param>
    internal void Set(bool tape, MediaSpeed speed)
    {
        if (tape) { _tape = speed; }
        else { _disk = speed; }
        if (!tape && _diskSkip is Upd765DiskSkip chip) { chip.IsOn = speed == MediaSpeed.Skip; }
        bool fast = speed != MediaSpeed.Normal;
        switch (target)
        {
            case Apple2DebugTarget apple when !tape: apple.FastDisk = fast; break;
            case Apple3DebugTarget apple when !tape: apple.FastDisk = fast; break;
            case Trs80Model2DebugTarget trs when !tape: trs.FastDisk = fast; break;
            case KayproDebugTarget kaypro when !tape: kaypro.FastDisk = fast; break;
            case PcDebugTarget pc when !tape: pc.FastDisk = fast; break;
            case AtDebugTarget at when !tape: at.FastDisk = fast; break;
            case PcjrDebugTarget pcjr when !tape: pcjr.FastDisk = fast; break;
            case Tandy1000DebugTarget tandy when !tape: tandy.FastDisk = fast; break;
            case SolDebugTarget sol when !tape: sol.FastDisk = fast; break;
            case Apple1DebugTarget apple when tape: apple.FastCassette = fast; break;
            case CocoDebugTarget coco when tape: coco.FastCassette = fast; break;
            case PetDebugTarget pet when tape: pet.FastCassette = fast; break;
            case Vic20DebugTarget vic when tape: vic.FastCassette = fast; break;
            case Trs80DebugTarget trs when tape: trs.FastCassette = fast; break;
            case Trs80Model3DebugTarget trs when tape: trs.FastCassette = fast; break;
            case AltairDebugTarget altair when tape: altair.FastCassette = fast; break;
            case ImsaiDebugTarget imsai when tape: imsai.FastCassette = fast; break;
            case SolDebugTarget sol when tape: sol.FastCassette = fast; break;
            case BbcDebugTarget bbc when tape: bbc.FastCassette = fast; break;
            case AtariDebugTarget atari when tape: atari.FastCassette = fast; break;
            case Trs80Model100DebugTarget trs when tape: trs.FastCassette = fast; break;
            case MsxDebugTarget msx when tape: msx.FastCassette = fast; break;
            case PcDebugTarget pc when tape: pc.FastCassette = fast; break;
            case PcjrDebugTarget pcjr when tape: pcjr.FastCassette = fast; break;
            case SpectrumDebugTarget spectrum when tape: spectrum.FastCassette = fast; break;
            case Zx81DebugTarget zx81 when tape: zx81.FastCassette = fast; break;
            case JupiterAceDebugTarget ace when tape: ace.FastCassette = fast; break;
            case CpcDebugTarget cpc when tape: cpc.FastCassette = fast; break;
        }
    }

    /// <summary>
    ///  Applies validated media speeds to the new target.
    /// </summary>
    /// <param name="settings">The tape and disk choices, if supplied.</param>
    internal void Apply((MediaSpeed? Tape, MediaSpeed? Disk) settings)
    {
        Set(tape: true, settings.Tape ?? MediaSpeed.Fast);
        Set(tape: false, settings.Disk ?? MediaSpeed.Fast);
    }

    /// <summary>
    ///  Resolves and validates the launch preferences before replacing the target.
    /// </summary>
    /// <param name="args">The merged launch arguments.</param>
    /// <returns>The tape and disk choices, if supplied.</returns>
    internal static (MediaSpeed? Tape, MediaSpeed? Disk) LaunchModes(JsonObject args)
    {
        if (args["mediaSpeedDefaults"] is not null and not JsonObject)
        {
            throw new ArgumentException("mediaSpeedDefaults must be an object.", nameof(args));
        }

        JsonObject? defaults = args["mediaSpeedDefaults"] as JsonObject;
        return (LaunchMode(args, tape: true) ?? (defaults?["tape"] is { } tape ? Parse(tape) : null),
            LaunchMode(args, tape: false) ?? (defaults?["disk"] is { } disk ? Parse(disk) : null));
    }

    /// <summary>
    ///  Gets an explicit launch preference, favoring the new mode over its legacy boolean.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <param name="tape">Whether to resolve tape rather than disk speed.</param>
    /// <returns>The launch preference, or null when neither setting was given.</returns>
    internal static MediaSpeed? LaunchMode(JsonObject args, bool tape)
    {
        if (args[tape ? "tapeSpeed" : "diskSpeed"] is { } mode) { return Parse(mode); }
        return args.Bool(tape ? "fastCassette" : "fastDisk") switch
        {
            true => MediaSpeed.Fast,
            false => MediaSpeed.Normal,
            null => null
        };
    }

    /// <summary>
    ///  Reads the explicit launch preference for paste pacing.
    /// </summary>
    /// <param name="configuration">The launch arguments.</param>
    /// <returns>Whether to run fast, or null if unspecified.</returns>
    internal static bool? LaunchPasteSpeed(JsonObject configuration) => configuration["pasteSpeed"] is not { } value
        ? null
        : Read(value) switch
        {
            MediaSpeed.Fast => true,
            MediaSpeed.Normal => false,
            _ => throw new ArgumentException("pasteSpeed must be normal or fast.")
        };

    /// <summary>
    ///  Writes both settings, with null for a kind not installed.
    /// </summary>
    /// <returns>The settings object.</returns>
    internal JsonObject ToJson() => new()
    {
        ["tape"] = HasTape ? Name(Tape) : null,
        ["disk"] = HasDisk ? Name(Disk) : null
    };

    /// <summary>
    ///  Finds an active device of the indicated media kind.
    /// </summary>
    /// <param name="tape">Whether to look for tape rather than disk.</param>
    /// <returns>The first busy device, or null.</returns>
    internal IDevice? Active(bool tape)
    {
        if (!tape && target is AltairDebugTarget altair) { return altair.ActiveDisk; }
        if (!tape && target is SolDebugTarget sol) { return sol.ActiveDisk; }
        IReadOnlyList<IDevice> devices = target.Devices.Installed;
        for (int i = 0; i < devices.Count; i++)
        {
            IDevice device = devices[i];
            if ((tape ? device is ITapeDrive : IsDisk(device)) && device.Activity != DeviceActivity.Idle)
            {
                return device;
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets whether the currently mounted media may reach a supported live Skip boundary.
    /// </summary>
    internal bool MaySkip =>
        DiskMaySkip
            || (_tape == MediaSpeed.Skip
                && target is PetDebugTarget pet
                && (DeckMaySkip(pet.Machine.Bus.Cassette1) || DeckMaySkip(pet.Machine.Bus.Cassette2)));

    /// <summary>
    ///  Gets whether the disk controller leaves out its own waits, whatever the host allows.
    /// </summary>
    internal bool ControllerSkips => _disk == MediaSpeed.Skip && _diskSkip is Upd765DiskSkip;

    private bool DiskMaySkip => _disk == MediaSpeed.Skip && _diskSkip is { MaySkip: true };

    private static bool DeckMaySkip(CommodoreDatasette deck) =>
        deck.Mode == TapeMode.Playing && deck.Tape is not null && deck.Position <= PetTapeSkip.HeaderStop;

    /// <summary>
    ///  Attempts a supported transfer at the machine's current instruction boundary.
    /// </summary>
    /// <param name="device">The device whose transfer completed or got shorter, when there is one to report.</param>
    /// <returns>Whether a transfer completed, so the machine goes on elsewhere in its program.</returns>
    internal bool TrySkip(out IDevice? device)
    {
        device = null;
        if (_disk == MediaSpeed.Skip && _diskSkip is { } disk)
        {
            if (disk.TryComplete(out device)) { return true; }
            if (device is not null) { return false; }
        }

        if (_tape != MediaSpeed.Skip
            || target is not PetDebugTarget pet
            || !pet.IsInstructionBoundary
            || PetTapeSkip.BoundaryFor(pet.Machine.Model) is not (not 0 and var entry)
            || pet.ProgramCounter != entry
            || Prepared(pet.Machine, pet.Machine.Bus.Ram[0xD4]) is not { } transfer
            || !transfer.TryComplete())
        {
            return false;
        }

        device = transfer.Drive;
        return true;
    }

    /// <summary>
    ///  Gets whether a Skip request is waiting for a supported transfer: a canonical tape is playing its header.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM reads the header in real guest time before Skip takes the data, so tape activity then is not a fallback.
    ///  </para>
    /// </remarks>
    internal bool TapeSkipPending
    {
        get
        {
            if (_tape != MediaSpeed.Skip || target is not PetDebugTarget pet) { return false; }
            PetMachine machine = pet.Machine;
            ReadOnlySpan<byte> ram = machine.Bus.Ram;
            byte port = ram[0xD4]; // FA: the cassette LOAD reads
            CommodoreDatasette? deck = port switch
            {
                1 => machine.Bus.Cassette1,
                2 => machine.Bus.Cassette2,
                _ => null
            };

            CommodoreDatasette other = port == 1 ? machine.Bus.Cassette2 : machine.Bus.Cassette1;

            // The checks the transfer's boundary makes that already hold while the header plays.
            return deck is not null
                && ram[0x9D] == 0 // VERCK: a LOAD, not a VERIFY
                && ram[0x78] == 2 // TXTPTR+1: in direct mode, from the input buffer
                && DeckMaySkip(deck)
                && !other.Motor
                && !machine.Keyboard.IsTyping
                && !machine.Keyboard.AnyPressed
                && Prepared(machine, port) is not null;
        }
    }

    /// <summary>
    ///  Gets the device running a requested Skip at Fast speed because its operation is not supported.
    /// </summary>
    /// <param name="tape">Whether to look for tape rather than disk.</param>
    /// <param name="hostAllowsSkip">
    ///  Whether the host would let a transfer skip now: no queued input, frozen memory, automation or watchpoint. A
    ///  controller that leaves out its own waits doesn't ask, since the program runs every instruction.
    /// </param>
    /// <returns>The device, or null when there is no fallback.</returns>
    internal IDevice? FallBack(bool tape, bool hostAllowsSkip = true)
    {
        if ((tape ? _tape : _disk) != MediaSpeed.Skip || Active(tape) is not { } device) { return null; }
        bool allows = hostAllowsSkip || (!tape && ControllerSkips);
        bool pending = allows && (tape ? TapeSkipPending : _diskSkip?.IsPending(device) == true);
        return pending ? null : device;
    }

    private PetTapeSkip? Prepared(PetMachine machine, byte port)
    {
        ref (CommodoreTape Tape, long Version, PetTapeSkip? Transfer)? cached = ref _cassette1;
        CommodoreDatasette deck;
        if (port == 1) { deck = machine.Bus.Cassette1; }
        else if (port == 2) { deck = machine.Bus.Cassette2; cached = ref _cassette2; }
        else { return null; }

        if (deck.Tape is not { } tape) { return null; }
        if (cached is not { } entry || !ReferenceEquals(entry.Tape, tape) || entry.Version != tape.Version)
        {
            cached = (tape, tape.Version, PetTapeSkip.Prepare(machine, deck));
            entry = cached.Value;
        }

        // The cache holds only the tape's check. A disk unit or a tape in the other Datasette, which can come and go
        // after it, refuses the transfer too.
        CommodoreDatasette other = port == 1 ? machine.Bus.Cassette2 : machine.Bus.Cassette1;
        return entry.Transfer is { } transfer && machine.Disks.Count == 0 && other.Tape is null ? transfer : null;
    }

    /// <summary>
    ///  Runs untracked cycles, checking supported Skip boundaries when a batch might reach one.
    /// </summary>
    /// <param name="cycles">The cycles to run.</param>
    /// <param name="allowSkip">Whether the host has no pending input that needs real guest time.</param>
    /// <returns>The device whose transfer was skipped, or null.</returns>
    internal IDevice? RunCycles(int cycles, bool allowSkip = true)
    {
        if (allowSkip && _tape == MediaSpeed.Skip && target is PetDebugTarget pet && NeedsPetCheck(pet, cycles))
        {
            return pet.RunMediaCycles(cycles, this);
        }

        if (allowSkip && DiskMaySkip && target is IMediaSkipTarget disk) { return disk.RunMediaCycles(cycles, this); }
        target.RunCycles(cycles);
        return TakeControllerReport();
    }

    /// <summary>
    ///  Runs untracked towards a machine-tick budget, as <see cref="IDebugTarget.RunWithinMachineTicks"/> does,
    ///  checking supported Skip boundaries when the batch might reach one.
    /// </summary>
    /// <param name="ticks">The machine ticks available; at least one cycle runs.</param>
    /// <param name="maximum">The maximum cycles to run, at least one.</param>
    /// <param name="allowSkip">Whether the host has no pending input that needs real guest time.</param>
    /// <returns>The device whose transfer was skipped, or null.</returns>
    internal IDevice? RunWithinMachineTicks(ulong ticks, int maximum, bool allowSkip = true)
    {
        if (allowSkip && _tape == MediaSpeed.Skip && target is PetDebugTarget pet)
        {
            int cycles = target.CyclesWithin(ticks, maximum);
            if (NeedsPetCheck(pet, cycles)) { return pet.RunMediaCycles(cycles, this); }
        }

        if (allowSkip && DiskMaySkip && target is IMediaSkipTarget disk)
        {
            return disk.RunMediaCycles(target.CyclesWithin(ticks, maximum), this);
        }

        target.RunWithinMachineTicks(ticks, maximum);
        return TakeControllerReport();
    }

    /// <summary>
    ///  Takes the report of a controller that leaves out its own waits, which needs no check at each instruction.
    /// </summary>
    /// <returns>The drive that began a run of transfers since the last call, or null.</returns>
    internal IDevice? TakeControllerReport()
    {
        if (!DiskMaySkip || _diskSkip is not Upd765DiskSkip chip) { return null; }
        chip.TryComplete(out IDevice? device);
        return device;
    }

    private bool NeedsPetCheck(PetDebugTarget pet, int cycles)
    {
        return NeedsPetCheck(pet.Machine, 1, cycles) || NeedsPetCheck(pet.Machine, 2, cycles);
    }

    // Pulses are microseconds and the PET's cycles are too, at 1 MHz.
    private bool NeedsPetCheck(PetMachine machine, byte port, int cycles)
    {
        CommodoreDatasette deck = port == 1 ? machine.Bus.Cassette1 : machine.Bus.Cassette2;
        if (deck.Mode != TapeMode.Playing
            || deck.Tape is not { } tape
            || deck.Position > PetTapeSkip.HeaderStop
            || Prepared(machine, port) is null)
        {
            return false;
        }

        int next = deck.Position + 1;
        return next >= PetTapeSkip.HeaderEnd || next >= tape.Pulses.Count || tape.Pulses[next] < cycles;
    }

    /// <summary>
    ///  Builds a protocol result for a media operation.
    /// </summary>
    /// <param name="tape">Whether the operation uses tape rather than disk.</param>
    /// <param name="requested">The selected mode.</param>
    /// <param name="effective">The mode that actually ran.</param>
    /// <param name="device">The device ID.</param>
    /// <param name="reason">The fallback reason, if any.</param>
    /// <returns>The result object.</returns>
    internal static JsonObject Outcome(bool tape, MediaSpeed requested, MediaSpeed effective, string device, string? reason = null) => new()
    {
        ["kind"] = tape ? "tape" : "disk",
        ["requested"] = Name(requested),
        ["effective"] = Name(effective),
        ["device"] = device,
        ["reason"] = reason
    };

    /// <summary>
    ///  Parses a media speed from a configuration value.
    /// </summary>
    /// <param name="value">The value to parse.</param>
    /// <returns>The parsed mode.</returns>
    internal static MediaSpeed Parse(JsonNode? value) =>
        Read(value) ?? throw new ArgumentException("Media speed must be normal, fast or skip.");

    /// <summary>
    ///  Reads a saved preference without applying an invalid setting.
    /// </summary>
    /// <param name="value">The value from settings.</param>
    /// <returns>The mode, or null if not recognized.</returns>
    internal static MediaSpeed? Read(JsonNode? value) => (value is JsonValue json && json.TryGetValue(out string? name) ? name : null) switch
    {
        "normal" => MediaSpeed.Normal,
        "fast" => MediaSpeed.Fast,
        "skip" => MediaSpeed.Skip,
        _ => null
    };

    /// <summary>
    ///  Gets the protocol name of a media speed.
    /// </summary>
    /// <param name="speed">The mode to name.</param>
    /// <returns>The protocol name.</returns>
    internal static string Name(MediaSpeed speed) => speed switch
    {
        MediaSpeed.Normal => "normal",
        MediaSpeed.Fast => "fast",
        MediaSpeed.Skip => "skip",
        _ => throw new ArgumentOutOfRangeException(nameof(speed))
    };

    private static bool IsDisk(IDevice device) => device is IDiskDrive or IBlockStorage;
}
