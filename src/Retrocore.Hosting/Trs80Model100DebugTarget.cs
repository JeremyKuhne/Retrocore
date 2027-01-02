// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Basic;
using Retrocore.Machines.Trs80Model100;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A TRS-80 Model 100 or Tandy 102 under the debugger: the 80C85, its ROM and RAM, the LCD and the keyboard.
/// </summary>
/// <remarks>
///  <para>
///   The ROM is the user's (see <see cref="Launch"/>). The call stack follows <c>CALL</c>, <c>RST</c> and the 8085's
///   TRAP and RST 5.5, 6.5 and 7.5, which push the program counter with no opcode fetch. The LCD's text is the ROM's
///   copy of the screen at <c>$FE00</c>, so a program that draws on the LCD itself shows only as pixels.
///  </para>
///  <para>
///   Keys are ASCII, with 8, 9 and 13 as DEL, TAB and ENTER and the other control codes from 1 to 26 as CTRL and a
///   letter, and these codes for the Model 100's own keys: 28 to 31 the arrows, right, left, up and down (the codes
///   its ROM gives them); 128 to 135 F1 to F8; 136 LABEL; 137 PRINT; 138 PASTE; 139 PAUSE, the PAUSE/BREAK key; 140
///   BREAK, the same key with SHIFT; and 141 GRPH, 142 CODE and 143 NUM, held with the next key typed.
///  </para>
/// </remarks>
internal sealed partial class Trs80Model100DebugTarget
    : MachineDebugTarget<I8080Stepper<Trs80Model100DebugTarget.Core>>, IRecordingTarget
{
    /// <summary>
    ///  The LCD's own colors, the only screen it has.
    /// </summary>
    internal const string LcdScreen = "lcd";

    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);
    private static readonly string[] s_screens = [LcdScreen];

    private readonly Trs80Model100Machine _machine;
    private readonly byte[] _pixels = new byte[Trs80Model100Lcd.Width * Trs80Model100Lcd.Height * 4];
    private string? _ramImagePath;

    /// <summary>
    ///  Gets whether the main ROM was built from the SDK's source rather than read from a dump.
    /// </summary>
    internal bool SdkRoms { get; init; }

    // The RAM as it was last written to the RAM image, or as the launch started it.
    private byte[]? _savedRam;

    // The emulated seconds the ROM takes to reach its menu after the power comes on.
    private const double BootSeconds = 3;

    /// <summary>
    ///  Wraps a machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Trs80Model100DebugTarget(Trs80Model100Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(this, machine), this, is8085: true);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
            ["retro/media"] = Media,
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Trs80Model100Machine Machine => _machine;

    private string ModelName => _machine.Variant == Trs80Model100Variant.Tandy102 ? "Tandy 102" : "TRS-80 Model 100";

    /// <inheritdoc/>
    public override string ThreadName => $"{ModelName} 80C85";

    /// <inheritdoc/>
    public override string Cpu => I8080Isa.Name8085;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8080Isa.InstructionSet8085;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => AltairDebugTarget.FrameOf(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set
        {
            I8080Registers registers = _machine.Processor.Registers;
            registers.PC = (ushort)value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 8085's TRAP and RST 5.5 to 7.5 as well as INTR's acknowledge: RST 7.5 comes every 3.9 ms, so an
    ///   instruction it lands on is met once, when it runs after the handler returns.
    ///  </para>
    /// </remarks>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Machine ticks keep counting while the CPU is powered off, so they diverge from
    ///   <see cref="IDebugTarget.CycleCount"/>.
    ///  </para>
    /// </remarks>
    public override bool HasOwnMachineClock => true;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   $E000 is RAM at every size, and below the ROM's variables at $F5F0; a program there owns the machine, as
    ///   BASIC's files and text may lie there in a small one.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0xE000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Trs80Model100MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Model100";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L"];

    /// <inheritdoc/>
    /// <remarks>The ROM's variables and hooks, from <c>$F5F0</c>.</remarks>
    public override (string Name, ushort Start, int Length) MemoryScope => ("System RAM", 0xF5F0, 256);

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The program is the one BASIC has open, a <c>.BA</c> file or BASIC's unsaved program; writing it moves the
    ///   files after it in RAM. Stepping by BASIC's lines, its call stack and its errors come from the SDK's source of
    ///   the ROM, for the ROMs it builds.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => BasicDialect.Model100;

    /// <inheritdoc/>
    public override string? BasicAwayMessage =>
        "BASIC is not at its prompt: choose BASIC on the menu, and stop any program it is running, then try again.";

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDisplay.Name"/>
    public override string DisplayName => "LCD";

    /// <inheritdoc cref="IDisplay.Kind"/>
    public override DisplayKind DisplayKind => DisplayKind.Lcd;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => s_screens;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => LcdScreen;
        set => DebugScreens.Require(value, s_screens);
    }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name != "PSW" ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address)
    {
        byte opcode = Peek(address);
        return I8080CallStack.CallLength(opcode, is8085: true) switch
        {
            3 => ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3),
            1 => ((ushort)(opcode == 0xCB ? 0x0040 : opcode & 0x38), 1),
            _ => null
        };
    }

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            if (address + index > 0xFFFF || _machine.Bus.Area((ushort)(address + index)) != Trs80Model100MemoryArea.Ram)
            {
                throw new ArgumentException($"Program must fit in RAM; ${address + index:X4} is not RAM.");
            }
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The names and lines are for the US Model 100's or Tandy 102's ROM, from the user's <c>Model100.asm</c>, the SDK's or
    ///   a listing (<see cref="SdkRomPart"/>). Another dump, such as a regional or patched ROM, gets none but a source of the
    ///   user's, and no BASIC thread. The option ROM has none.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (_, _) => [new(Trs80Model100MemoryArea.Rom, 0, Trs80Model100Roms.RomSize)]);
        AssemblyResult? lines, names;
        try
        {
            (lines, names) = SdkRomPart.FindWithNames(
                debug,
                Trs80Model100SdkModules.Symbols,
                Trs80Model100SdkModules.SourceDirectory(directory),
                Trs80Model100SdkModules.Source,
                _machine.Variant == Trs80Model100Variant.Tandy102
                    ? (Trs80Model100Variant[])[Trs80Model100Variant.Tandy102, Trs80Model100Variant.Model100]
                    : [Trs80Model100Variant.Model100, Trs80Model100Variant.Tandy102],
                Trs80Model100SdkModules.Assemble,
                Trs80Model100MemoryArea.Rom,
                _machine.Roms.Main.Span,
                processor: "I8085");
        }
        catch (InvalidDataException)
        {
            // An SDK source with errors, as one being edited since the launch built the ROM, maps nothing.
            return;
        }

        if (lines is not null) { debug.Add(new SourceMapModule(lines, Trs80Model100MemoryArea.Rom)); }
        names ??= FolderSource("MENU", "MAIN", "ERRTAB", "MNUERR");
        if (names is not null) { AddBasic(names); }
    }

    // The ROM row's value: the model a build is for, or the dump its digest names.
    private string RomValue()
    {
        Trs80Model100Variant? model = SdkRoms ? _machine.Variant : Trs80Model100Roms.Identify(_machine.Roms.Main.Span);
        string which = model == Trs80Model100Variant.Tandy102 ? "Tandy 102's" : "Model 100's";
        if (model is null)
        {
            return "32 KB, not a dump known here";
        }

        return SdkRoms ? $"32 KB, the {which}, built from the SDK's source" : $"32 KB, the US {which}";
    }

    /// <inheritdoc/>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is Trs80Model100MemoryArea.Rom or Trs80Model100MemoryArea.OptionRom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RESET button, which is the power switch's restart: the CPU starts at $0000 with the devices reset, and the
    ///   ROM finds RAM still valid. It turns a machine that software turned off back on.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        base.Reset();
        Stepper.Forget();
    }

    /// <summary>
    ///  Gets the file the RAM is kept in between sessions, or null when the launch named none.
    /// </summary>
    internal string? RamImagePath => _ramImagePath;

    /// <inheritdoc/>
    public string RecordingName => "The RAM image";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Writes the RAM to the launch's <c>ramImage</c>, as the battery keeps it when the machine is switched off: to a
    ///   file beside it first, then over it, so a save that fails leaves the image as it was, and the save can be
    ///   tried again. The CPU's state is not kept, as it is not when the power goes, so the next session starts with
    ///   the power coming on.
    ///  </para>
    ///  <para>
    ///   A recording on the cassette is not written: it is a changed tape, saved as a disk is and kept in the recovery
    ///   journal.
    ///  </para>
    /// </remarks>
    public void SaveRecordings() => SaveRamImage(onlyChanged: false);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RAM is written as it is at the checkpoint, between two of the CPU's instructions but perhaps in the middle
    ///   of a program's change to its files, as the battery keeps it when the power goes at that moment.
    ///  </para>
    /// </remarks>
    public void CheckpointRecordings() => SaveRamImage(onlyChanged: true);

    private void SaveRamImage(bool onlyChanged)
    {
        if (_ramImagePath is not { } path) { return; }
        byte[] ram = _machine.SaveRam();
        if (onlyChanged && _savedRam is not null && ram.AsSpan().SequenceEqual(_savedRam)) { return; }
        string temporary = $"{path}.{Environment.ProcessId}.tmp";
        try
        {
            File.WriteAllBytes(temporary, ram);
            File.Move(temporary, path, overwrite: true);
            _savedRam = ram;
        }
        finally
        {
            if (File.Exists(temporary)) { File.Delete(temporary); }
        }
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Trs80Model100,
        ["model"] = ModelName,
        ["cycles"] = CycleCount,
        ["poweredOff"] = _machine.IsPoweredOff
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = 40,
        ["rows"] = _machine.ScreenText().Select(line => line.PadRight(40)).ToJsonArray(),
        ["video"] = VideoObject(),
        ["screen"] = LcdScreen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Lcd.Render(_pixels, scanned: true);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (Trs80Model100Lcd.Width, Trs80Model100Lcd.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Trs80Model100Bus bus = _machine.Bus;
        return
        [
            new(
                "model",
                ModelName,
                "OKI 80C85 at 2.4576 MHz",
                "The launch's model option: 100 or 102; with none, a known ROM tells its model by its digest, and any other is a Model 100."),
            RomRow(
                RomValue(),
                SdkRoms
                    ? "BASIC, TEXT, TELCOM, ADDRSS and SCHEDL, from the SDK's sources (roms is sdk, or no dumps were found)."
                    : "BASIC, TEXT, TELCOM, ADDRSS and SCHEDL; the user's, from rom, romDirectory, RETROCORE_TRS80M100_ROMS or the cache's trs80m100-roms folder."),
            new(
                "optionRom",
                "Option ROM",
                _machine.Roms.Option.Length is > 0 and int option ? $"{option / 1024.0:0.#} KB{(bus.OptionRomSelected ? ", selected" : "")}" : "none",
                "The launch's optionRom option; port $E0 bit 0 puts it over $0000-$7FFF."),
            new(
                "memory",
                "Memory",
                $"{_machine.Configuration.RamKilobytes} KB at ${bus.RamStart:X4}-$FFFF",
                "The launch's ramKilobytes option: 8, 16, 24 or 32."),
            new("lcd", "LCD", "240x64, ten HD44102 drivers", "40 characters by 8 lines."),
            new(
                "clock",
                "Clock",
                $"uPD1990AC, TP at {bus.Clock.TimingPulseHertz} Hz on RST 7.5",
                "The launch's time option sets it; the host's time by default."),
            new(
                "power",
                "Power",
                _machine.IsPoweredOff ? "off" : "on",
                "Software turns it off with port $BA bit 4; Reset turns it back on."),
            new(
                "ramImage",
                "RAM image",
                _ramImagePath ?? "none",
                "The launch's ramImage option: the file that keeps the RAM between sessions, saved as the session ends."),
            new(
                "files",
                "Files",
                Files(),
                "The files in RAM's directory, without the ROM's own programs and its hidden entries; the launch's files option puts host files in it."),
            new(
                "cassette",
                "Cassette",
                _machine.Bus.CassetteDrive.Media?.Label ?? "empty",
                "SOD and SID, the motor on port $E0 bit 3; the launch's cassette option puts a WAV file's tape in.",
                [_machine.Bus.CassetteDrive.Id]),
            new(
                "tpdd",
                "Disk drive",
                _machine.Bus.Serial.DiskDrive.Media?.Label ?? "unplugged",
                "A Portable Disk Drive on the RS-232 port while it holds a .pdd1 or .pdd2 disk or a host folder; the launch's tpdd option puts one in.",
                [_machine.Bus.Serial.DiskDrive.Id]),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : "piezo buzzer",
                "The launch's sound option: the buzzer, from port B bit 5 or the 81C55's timer."),
            new(
                "io",
                "Serial",
                "RS-232 port",
                "The serial device; the modem has no line and the wand is not connected."),
            LaunchPrinter.Row(bus.PrinterPort)
        ];
    }

    // The files in RAM's directory; before the ROM has set it up, whatever its bytes say.
    private string Files()
    {
        IReadOnlyList<Model100File> files = new Model100Files(BasicMemory).List();
        return files.Count == 0 ? "none" : string.Join(", ", files.Select(file => file.Name));
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = Trs80Model100Lcd.Width,
        ["height"] = Trs80Model100Lcd.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        _machine.Lcd.Render(_pixels, scanned: true);
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
