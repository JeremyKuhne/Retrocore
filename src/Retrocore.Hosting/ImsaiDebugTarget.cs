// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Imsai;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  An IMSAI 8080 under the debugger: the 8080, RAM, and the terminal on the SIO 2.
/// </summary>
/// <remarks>
///  <para>
///   The IMSAI has no ROM, so a launch with no <c>source</c> or <c>program</c> starts at address 0 in empty RAM. Its
///   options are <c>ramKilobytes</c> (1-64, default 64), <c>switches</c> (the front panel's 16 switches, whose high 8
///   a program reads), <c>baudRate</c> (the SIO 2's, default 9600) and <c>upperCase</c>.
///  </para>
///  <para>
///   The machine stops at power-on and after RESET until RUN is pressed. The debugger is what stops it here, so the
///   target presses RUN each time.
///  </para>
/// </remarks>
internal sealed partial class ImsaiDebugTarget
    : MachineDebugTarget<I8080Stepper<ImsaiDebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);

    private readonly ImsaiMachine _machine;
    private readonly byte[] _pixels;

    // The terminal is white on black; a monitor of another phosphor shows it in that color.
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Wraps a machine, and presses RUN.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal ImsaiDebugTarget(ImsaiMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this, is8085: false);
        _pixels = new byte[machine.Terminal.Width * machine.Terminal.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
            ["imsai/clearScreen"] = _ =>
            {
                _machine.Terminal.ClearScreen();
                return [];
            }
        };

        machine.FrontPanel.Run();
    }

    /// <summary>
    ///  Builds a target from a launch configuration.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The target.</returns>
    internal static ImsaiDebugTarget Launch(JsonObject args) => new(
        new ImsaiMachine(
            new ImsaiConfiguration
            {
                RamKilobytes = args.Int("ramKilobytes") ?? 64,
                Switches = checked((ushort)(args.Int("switches") ?? 0)),
                BaudRate = args.Int("baudRate") ?? 9600,
                UpperCase = args.Bool("upperCase") ?? false
            }));

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal ImsaiMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => "IMSAI 8080";

    /// <inheritdoc/>
    public override string Cpu => I8080Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8080Isa.InstructionSet;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => AltairDebugTarget.FrameOf(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set => _machine.Processor.Registers = _machine.Processor.Registers with { PC = (ushort)value };
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x0100;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => ImsaiMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "IMSAI";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Page zero", 0x0000, 256);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.Monochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name != "PSW" ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address)
    {
        byte opcode = Peek(address);
        return I8080CallStack.CallLength(opcode, is8085: false) switch
        {
            3 => ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3),
            1 => ((ushort)(opcode & 0x38), 1),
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
            if (address + index > 0xFFFF || _machine.Bus.Area((ushort)(address + index)) != ImsaiMemoryArea.Ram)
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
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        // The IMSAI has no ROM.
    }

    /// <inheritdoc/>
    public override void Reset()
    {
        base.Reset();
        Stepper.Forget();
        _machine.FrontPanel.Run();
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Imsai,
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
            ["video"] = VideoObject(),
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

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Terminal.Width, _machine.Terminal.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        ImsaiConfiguration configuration = _machine.Configuration;
        return
        [
            new(
                "model",
                "IMSAI 8080",
                "8080 at 2 MHz",
                "IMS Associates' S-100 computer, with the MPU-A; it has no ROM, so it starts at $0000 in RAM."),
            new("memory", "Memory", $"{configuration.RamKilobytes} KB at $0000", "The launch's ramKilobytes option: 1 to 64."),
            new(
                "serial",
                "SIO 2",
                $"Two 8251 USARTs at ports $02 and $04, {configuration.BaudRate} baud",
                "The terminal is on channel A, at ports $02 and $03; channel B has nothing connected. The launch's baudRate "
                    + "option sets both."),
            new(
                "terminal",
                "Terminal",
                configuration.UpperCase ? "80x24, ADM-3A controls, caps lock" : "80x24, ADM-3A controls",
                "A glass teletype: ^H ^J ^K ^L move the cursor, ^Z clears, ESC = row column places it."),
            new(
                "panel",
                "Front panel",
                $"Switches ${_machine.FrontPanel.Switches:X4}, programmed output ${_machine.Bus.ProgrammedOutput:X2}",
                "The launch's switches option; IN $FF reads the high 8, and OUT $FF lights the programmed output lights.")
        ];
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args) =>
        throw new ArgumentException($"{device.Info.Name} does not support {action}.");

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _machine.Terminal.Width,
        ["height"] = _machine.Terminal.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        RenderVideo();
        return new JsonObject
        {
            ["width"] = _machine.Terminal.Width,
            ["height"] = _machine.Terminal.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }
}
