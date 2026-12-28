// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Spectrum;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The ZX Interface 1 and its Microdrives.
internal sealed partial class SpectrumDebugTarget
{
    // MAME's set with the interface's ROMs.
    private const string Interface1Set = "spectrum_intf1";

    // The Microdrives of a launch that doesn't say how many.
    private const int UsualMicrodrives = 2;

    // Where the interface's ROM, either version of it, gives an error to BASIC: with one of the Spectrum's ROM's, which it
    // has put in ErrorNumber, and with one of its own, whose code is at the address on the stack.
    private const ushort Interface1GivesBack = 0x0068;
    private const ushort Interface1Report = 0x0023;

    // CHANS, where the channels are: right after the Spectrum's system variables, or after the interface's, which its ROM
    // makes room for. The first of those is FLAGS3: how far the ROM has gone with a statement, and whether a program takes
    // its errors.
    private const ushort Channels = 0x5C4F;
    private const ushort Interface1Flags = 0x5CB6;
    private const byte TakesErrors = 0x04;

    private static readonly string[] s_interface1Errors =
    [
        "Nonsense in BASIC", "Invalid stream number", "Invalid device expression", "Invalid name",
        "Invalid drive number", "Invalid station number", "Missing name", "Missing station number",
        "Missing drive number", "Missing baud rate", "Header mismatch error", "Stream already open",
        "Writing to a 'read' file", "Reading a 'write' file", "Drive 'write' protected", "Microdrive full",
        "Microdrive not present", "File not found", "Hook code error", "CODE error", "MERGE error",
        "Verification has failed", "Wrong file type"
    ];

    /// <inheritdoc/>
    public override bool BasicProgramMoves => _machine.Bus.Interface1 is not null;

    // Whether the Z80 is in the interface's ROM, whose addresses are the Spectrum's ROM's too.
    private bool InInterface1 => _machine.Bus.AreaAt(0) == SpectrumMemoryArea.Interface1;

    // BASIC's place for an address in the interface's ROM. It takes the Spectrum's ROM's errors first, and gives back those
    // that aren't of a statement of its own, past ReportErrorInL. "Program finished" has the OK report's code.
    private ushort Interface1Place(ushort pc) => pc switch
    {
        Interface1GivesBack => ErrorPlace(Peek(ErrorNumber)),
        Interface1Report => Interface1ErrorCode == OkCode ? Report : ReportErrorInL,
        _ => Ending
    };

    private byte Interface1ErrorCode => Peek((ushort)Word(_machine.Processor.Registers.SP));

    private string Interface1Error()
    {
        int code = Interface1ErrorCode;
        return code < s_interface1Errors.Length ? s_interface1Errors[code] : $"ZX Interface 1 error {code}";
    }

    // Takes the interface's ROM out when a debugger moves the Z80, and forgets what the ROM had begun: a motor left on while
    // it records would erase the cartridge.
    private void LeaveInterface1()
    {
        if (_machine.Bus.Interface1 is null) { return; }
        _machine.Bus.LeaveInterface1();
        if (Word(Channels) != Interface1Flags) { Poke(Interface1Flags, 0); }
    }

    /// <summary>
    ///  Connects the ZX Interface 1 that a launch asks for, with <c>interface1</c> or by naming <c>microdrives</c>, and
    ///  puts the cartridges in.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <exception cref="ArgumentException">An argument is wrong or the ROM's dump is missing.</exception>
    private void ConnectInterface1(JsonObject args)
    {
        string?[] cartridges = args.ImagePaths("microdrives", "Programs.mdr");
        if (!WantsInterface1(args))
        {
            if (cartridges.Length == 0) { return; }
            throw new ArgumentException("microdrives need the ZX Interface 1: leave out interface1 or set it to true.");
        }

        if (!_machine.Bus.TakesCartridges)
        {
            throw new ArgumentException("The ZX Interface 1 doesn't work on a Spectrum +2A or +3.");
        }

        if (cartridges.Length > SpectrumInterface1.MaximumDrives)
        {
            throw new ArgumentException($"The ZX Interface 1 takes {SpectrumInterface1.MaximumDrives} Microdrives.");
        }

        SpectrumInterface1 interface1 = new(
            Interface1Rom(args),
            Math.Max(cartridges.Length, UsualMicrodrives),
            _machine.Bus.Ula.Timing.ClockHertz);

        _machine.AddInterface1(interface1);
        for (int drive = 0; drive < cartridges.Length; drive++)
        {
            if (cartridges[drive] is not { Length: > 0 } cartridge) { continue; }
            if (!File.Exists(cartridge)) { throw new ArgumentException($"The cartridge {cartridge} doesn't exist."); }
            try
            {
                InsertMicrodrive(interface1.Drives[drive], cartridge);
            }
            catch (Exception exception)
                when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                throw new ArgumentException($"The cartridge {cartridge} cannot be loaded: {exception.Message}", exception);
            }
        }
    }

    // Whether a launch has the interface: it says so, or has cartridges for its Microdrives.
    private static bool WantsInterface1(JsonObject args) =>
        args.Bool("interface1") ?? args["microdrives"] is JsonArray { Count: > 0 };

    // The interface's ROM is looked for in the machine's folders, whatever roms says of the machine's own.
    private static byte[] Interface1Rom(JsonObject args)
    {
        int version = args.Int("interface1Rom") ?? 2;
        if (version is not (1 or 2)) { throw new ArgumentException("interface1Rom must be 1 or 2."); }
        string file = $"if1-{version}.rom";
        string what = $"MAME's {Interface1Set} set unzipped, in its folder or alone";
        foreach (string folder in LaunchRoms.Folders(args, RomVariable, RomFolder))
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            if (LaunchRoms.LoadFrom(folder, named, directory => LaunchRoms.Load(() => Load(directory), what)) is { } found)
            {
                return found;
            }
        }

        throw new MissingRomsException(
            $"The ZX Interface 1's ROM is missing: put {file} of {what}, in romDirectory's folder or {RomVariable}'s.");

        byte[] Load(string directory)
        {
            string path = Path.Join(directory, file);
            byte[] rom = File.ReadAllBytes(File.Exists(path) ? path : Path.Join(directory, Interface1Set, file));
            return rom.Length == SpectrumInterface1.RomSize
                ? rom
                : throw new InvalidDataException($"{file} is 8K, not {rom.Length} bytes.");
        }
    }

    // The image is read before the cartridge in the drive comes out, so one that cannot be read leaves it.
    private static void InsertMicrodrive(MicrodriveUnit drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        MicrodriveCartridge cartridge = MicrodriveCartridge.Read(bytes);
        drive.Insert(cartridge, full);
        MediaActions.Register(cartridge, full, new MicrodriveCartridgeCodec(), bytes);
    }

    private static HardwareRow Interface1Row(SpectrumInterface1 interface1) => new(
        "interface1",
        "ZX Interface 1",
        string.Join(
            ", ",
            interface1.Drives.Select(drive => $"{drive.Info.ShortName}: {Path.GetFileName(drive.Media?.Label) ?? "empty"}")),
        "The launch's interface1 option: 8K of ROM that adds the Microdrives, which the microdrives option puts .mdr "
            + "cartridges in, to BASIC.",
        [.. interface1.Drives.Select(drive => drive.Id)]);
}
