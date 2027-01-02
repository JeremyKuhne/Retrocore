// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Roms;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Osi;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  An Ohio Scientific Model 400 under the debugger: the CPU, the 1 KB of RAM and its mirrors, the PROMs, the ACIA's
///  serial terminal and the optional PIA. <see cref="Osi400M6502DebugTarget"/> and <see cref="Osi400M6800DebugTarget"/>
///  add the CPU's part.
/// </summary>
/// <typeparam name="TStepper">The stepper for the machine's CPU.</typeparam>
internal abstract class Osi400DebugTarget<TStepper>
    : MachineDebugTarget<TStepper>, IOsi400DebugTarget where TStepper : struct, IStepper
{
    private readonly Osi400Machine _machine;
    private readonly byte[] _pixels;

    // The terminal is white on black; a monitor of another phosphor shows it in that color.
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Wraps a machine; the CPU's class creates the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    private protected Osi400DebugTarget(Osi400Machine machine)
        : base(machine)
    {
        _machine = machine;
        _pixels = new byte[machine.Terminal.Width * machine.Terminal.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
            ["osi400/clearScreen"] = _ =>
            {
                _machine.Terminal.ClearScreen();
                return [];
            }
        };
    }

    /// <inheritdoc/>
    public Osi400Machine Machine => _machine;

    /// <inheritdoc/>
    public override abstract string ThreadName { get; }

    /// <inheritdoc/>
    public override abstract string Cpu { get; }

    /// <inheritdoc/>
    public override abstract Isa.InstructionSet InstructionSet { get; }

    /// <inheritdoc/>
    public override abstract DebugRegisters Registers { get; }

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override abstract DebugFrame Frame { get; }

    /// <inheritdoc/>
    public override abstract uint ProgramCounter { get; set; }

    /// <inheritdoc/>
    public override abstract bool IsTakingInterrupt { get; }

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   Page 2: the 65A keeps its addresses in page 0 (<c>$FC-$FF</c>) and its stack and registers in page 1, and the
    ///   68A its registers and stack in page 3, which its <c>$1Fxx</c> image mirrors.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x0200;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Osi400MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Osi400";

    /// <inheritdoc/>
    public override abstract IReadOnlyList<string> UsedRegisters { get; }

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", 0x0000, Osi400Bus.RamSize);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WhiteMonochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Terminal.Width, _machine.Terminal.Height);

    /// <inheritdoc/>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is Osi400MemoryArea.Prom or Osi400MemoryArea.SecondProm;

    /// <inheritdoc/>
    public override abstract (uint Target, int Length)? CallAt(uint address);

    /// <inheritdoc/>
    public override abstract string? Trap(uint address);

    /// <inheritdoc/>
    public void Boot(double seconds)
    {
        _machine.RunFor(TimeSpan.FromSeconds(seconds));
        for (int cycle = 0; cycle < 64 && !IsInstructionBoundary; cycle++) { StepCycle(); }
    }

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <remarks>
    ///  <para>
    ///   The 1 KB of RAM answers every 1 KB through <c>$EFFF</c>, so a program must fit within <c>$0000-$03FF</c>, or
    ///   one of its mirrors: one that ran past the end would wrap through a mirror and write over the start of RAM.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 0 or > 0xFFFF || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in the address space.");
        }

        // RAM answers whole 1 KB blocks, so a program within one block that starts in RAM is all in RAM.
        int end = address + bytes.Length - 1;
        if (bytes.Length > 0 && _machine.Bus.Area((ushort)address) != Osi400MemoryArea.Ram)
        {
            throw new ArgumentException($"Program must fit in RAM; ${address:X4} is not RAM.");
        }

        if ((address & (Osi400Bus.RamSize - 1)) + bytes.Length > Osi400Bus.RamSize)
        {
            throw new ArgumentException(
                $"Program must fit in the 1 KB of RAM, $0000-$03FF or a mirror of it; ${address:X4}-${end:X4} wraps.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, PartsOf);
        string folder = Osi400SdkModules.SdkDirectory(directory);
        foreach ((Func<string, AssemblyResult> assemble, string source, Osi400MemoryArea area, int origin)
            in Proms())
        {
            // The SDK's source maps a PROM only where it builds the bytes the machine has, so an image of another version
            // steps by its disassembly. A source of the user's own maps the statements that agree.
            if (SdkRomPart.Find(
                debug,
                Osi400SdkModules.Symbols,
                folder,
                source,
                assemble,
                area,
                Prom(origin),
                origin,
                Cpu) is { } result)
            {
                debug.Add(new SourceMapModule(result, area));
            }
        }
    }

    // The 68A2 is the 6800's only PROM, at the address where the 6502's second one is.
    private static IEnumerable<RomChipPart> PartsOf(string hardware, string socket) => hardware switch
    {
        Osi400Launch.BootHardware => [new(Osi400MemoryArea.SecondProm, Osi400SdkModules.SecondPromOrigin, Osi400Roms.PromSize)],
        Osi400Launch.SecondHardware => [new(Osi400MemoryArea.Prom, Osi400SdkModules.SecondPromOrigin, Osi400Roms.PromSize)],
        _ => [new(Osi400MemoryArea.Prom, Osi400SdkModules.PromOrigin, Osi400Roms.PromSize)]
    };

    /// <summary>
    ///  Gets the sources that build the PROMs the machine has, with the areas they answer in and where they start.
    /// </summary>
    /// <returns>Each PROM's build, source, area and first address.</returns>
    private protected abstract IEnumerable<(Func<string, AssemblyResult> Assemble, string Source, Osi400MemoryArea Area, int Origin)> Proms();

    /// <summary>
    ///  Reads a PROM's bytes from the machine.
    /// </summary>
    /// <param name="origin">Where it starts.</param>
    /// <returns>Its 256 bytes.</returns>
    private protected byte[] Prom(int origin)
    {
        byte[] prom = new byte[Osi400Roms.PromSize];
        for (int index = 0; index < prom.Length; index++) { prom[index] = _machine.Bus.Peek((ushort)(origin + index)); }
        return prom;
    }

    /// <summary>
    ///  Gets the launch's model, the CPU: <c>6502</c> or <c>6800</c>.
    /// </summary>
    private protected abstract string Model { get; }

    /// <summary>
    ///  Gets the hardware row for the model and its CPU.
    /// </summary>
    private protected abstract HardwareRow ModelRow { get; }

    /// <summary>
    ///  Gets the PROMs the machine has, as the hardware's PROMs row shows them.
    /// </summary>
    private protected abstract string PromsValue { get; }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Osi400,
        ["model"] = Model,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        SerialTerminal terminal = _machine.Terminal;
        string[] rows = new string[SerialTerminal.Rows];
        for (int row = 0; row < rows.Length; row++) { rows[row] = terminal.Line(row); }
        return new JsonObject
        {
            ["columns"] = SerialTerminal.Columns,
            ["rows"] = rows.ToJsonArray(),
            ["cursor"] = new JsonObject { ["row"] = terminal.CursorRow, ["column"] = terminal.CursorColumn },
            ["video"] = VideoState(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Terminal.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject VideoState() => new JsonObject
    {
        ["width"] = _machine.Terminal.Width,
        ["height"] = _machine.Terminal.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Osi400Configuration configuration = _machine.Configuration;
        return
        [
            ModelRow,
            new(
                "memory",
                "Memory",
                "1 KB at $0000",
                "Eight 2102s, IC-C to IC-J; the partial decoding answers every 1 KB through $EFFF."),
            new(
                "serial",
                "ACIA",
                $"MC6850 at $FC00, {configuration.BaudRate} baud",
                "The terminal's serial port: A0 selects control and status, or data. The launch's baudRate option, 1 to 9600."),
            new(
                "pia",
                "PIA",
                configuration.Pia ? "MC6821 at $FD00" : "none",
                "The launch's pia option: the optional PIA at IC-A, with nothing connected to its ports."),
            RomRow(
                "proms",
                "PROMs",
                PromsValue,
                "The launch's monitor and bootProm options: 1702As, each the SDK's source or an image in romDirectory."),
            new(
                "terminal",
                "Terminal",
                "80x24, ADM-3A controls",
                "A glass teletype on the ACIA: ^H ^J ^K ^L move the cursor, ^Z clears, ESC = row column places it.")
        ];
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args) =>
        throw new ArgumentException($"{device.Info.Name} does not support {action}.");

    private JsonObject VideoFrame()
    {
        JsonObject frame = VideoState();
        frame["pixels"] = Convert.ToBase64String(RenderVideo());
        return frame;
    }
}
