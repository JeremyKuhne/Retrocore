// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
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
    ///  Connects the ZX Interface 1 that a launch asks for, with <c>interface1</c> or by naming <c>microdrives</c> or a
    ///  printer for its serial port, puts the cartridges in, and connects the printer.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <exception cref="ArgumentException">An argument is wrong or the ROM's dump is missing.</exception>
    private void ConnectInterface1(JsonObject args)
    {
        string?[] cartridges = args.ImagePaths("microdrives", "Programs.mdr");
        if (!WantsInterface1(args))
        {
            bool hasPrinter = HasSerialPrinter(args);
            if (cartridges.Length == 0 && !hasPrinter) { return; }
            string needs = hasPrinter ? $"printer {args.String("printer")} needs" : "microdrives need";
            throw new ArgumentException($"{needs} the ZX Interface 1: leave out interface1 or set it to true.");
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
            Interface1Rom(args, Library),
            Math.Max(cartridges.Length, UsualMicrodrives),
            _machine.Bus.Ula.Timing.ClockHertz);

        ConnectSerialPort(args, interface1.Serial);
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

    // What is at the other end of the serial port's cable. BASIC's "t" channel ends lines with a return and a line feed.
    private static void ConnectSerialPort(JsonObject args, SpectrumSerialPort port)
    {
        int baud = args.Int("serialBaud") ?? SpectrumSerialPort.DefaultBaudRate;
        if (baud is < SpectrumSerialPort.LowestBaudRate or > SpectrumSerialPort.HighestBaudRate)
        {
            throw new ArgumentException(
                $"serialBaud must be {SpectrumSerialPort.LowestBaudRate} to {SpectrumSerialPort.HighestBaudRate}.");
        }

        port.BaudRate = baud;
        if (HasSerialPrinter(args))
        {
            LaunchPrinter.ConnectSerial(args, ClockRate.FromHertz(port.ClockHertz), "the ZX Interface 1's serial port", port.Connect);
        }
    }

    // Whether a launch has the interface: it says so, or has cartridges for its Microdrives or a printer for its serial port.
    private static bool WantsInterface1(JsonObject args) =>
        args.Bool("interface1") ?? (args["microdrives"] is JsonArray { Count: > 0 } || HasSerialPrinter(args));

    // Whether a launch's printer goes on the interface's serial port, as all but Sinclair's do. The +2A and +3 have a port
    // of their own for them.
    private static bool HasSerialPrinter(JsonObject args) =>
        args.String("model") is not ("plus2a" or "plus3")
            && PrinterModel.FindParallel(args.String("printer") ?? "") is not null;

    // The interface's ROM: the library's, or as roms says the dump in the machine's folders or the SDK's build of it.
    private static byte[] Interface1Rom(JsonObject args, LibraryRoms? library)
    {
        int? asked = args.Int("interface1Rom");
        int version = asked ?? SpectrumSdkModules.Interface1Versions;
        if (version is < 1 or > SpectrumSdkModules.Interface1Versions)
        {
            throw new ArgumentException("interface1Rom must be 1 or 2.");
        }

        if (library is not null)
        {
            string? usual = asked is null ? null : FormattableString.Invariant($"zx-interface1-{version}");
            return library.Choose(args, "zx-interface1", usual: usual).Read("rom");
        }

        string mode = args.String("roms") ?? "auto";
        string file = $"if1-{version}.rom";
        string what = $"MAME's {Interface1Set} set unzipped, in its folder or alone";
        foreach (string folder in mode == "sdk" ? [] : LaunchRoms.Folders(args, RomVariable, RomFolder))
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            try
            {
                if (LaunchRoms.LoadFrom(folder, named, directory => LaunchRoms.Load(() => Load(directory), what)) is { } found)
                {
                    return found;
                }
            }
            catch (MissingRomsException) when (mode != "dumps")
            {
                // The folder has the Spectrum's ROM alone.
            }
        }

        return mode == "dumps"
            ? throw new MissingRomsException(
                $"The ZX Interface 1's ROM is missing: put {file} of {what}, in romDirectory's folder or {RomVariable}'s.")
            : SpectrumSdkModules.BuildInterface1(args.FullPath("sdkRoms"), version);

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
            interface1.Drives.Select(drive => $"{drive.Info.ShortName}: {Path.GetFileName(drive.Media?.Label) ?? "empty"}"))
            + $"; serial port at {interface1.Serial.BaudRate} baud",
        "The launch's interface1 option: 8K of ROM that adds the Microdrives, which the microdrives option puts .mdr "
            + "cartridges in, and the serial port, at the launch's serialBaud, to BASIC. Without a printer the port sends to a "
            + "file named with Record, and holds what it gets until there is one.",
        [.. interface1.Drives.Select(drive => drive.Id), interface1.Serial.Device.Id]);
}
