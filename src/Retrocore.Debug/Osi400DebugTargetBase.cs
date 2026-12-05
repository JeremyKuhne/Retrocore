// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines;
using Retrocore.Machines.OhioScientific;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  Shared debugger behavior for the Model 400's CPU variants.
/// </summary>
/// <typeparam name="TStepper">The CPU-specific instruction stepper.</typeparam>
internal abstract class Osi400DebugTargetBase<TStepper> : MachineDebugTarget<TStepper>, IOsi400DebugTarget
    where TStepper : struct, IStepper
{
    private readonly Osi400Bus _bus;
    private readonly Osi400Configuration _configuration;
    private readonly byte[] _pixels;
    private readonly string _monitorSource;
    private readonly string _monitorFolder;
    private readonly int _monitorOrigin;
    private readonly IReadOnlyDictionary<string, long> _monitorSymbols;
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Creates the shared target state.
    /// </summary>
    /// <param name="machine">The machine and its capabilities.</param>
    /// <param name="bus">The shared Model 400 hardware bus.</param>
    /// <param name="configuration">The machine's interface configuration.</param>
    /// <param name="monitorSource">The monitor source filename.</param>
    /// <param name="monitorFolder">The monitor source folder.</param>
    /// <param name="monitorOrigin">The monitor's assembled address.</param>
    /// <param name="monitorSymbols">Predefined symbols used to assemble the monitor.</param>
    protected Osi400DebugTargetBase(
        IMachine machine,
        Osi400Bus bus,
        Osi400Configuration configuration,
        string monitorSource,
        string monitorFolder,
        int monitorOrigin,
        IReadOnlyDictionary<string, long>? monitorSymbols = null)
        : base(machine)
    {
        _bus = bus;
        _configuration = configuration;
        _monitorSource = monitorSource;
        _monitorFolder = monitorFolder;
        _monitorOrigin = monitorOrigin;
        _monitorSymbols = monitorSymbols ?? new Dictionary<string, long>();
        _pixels = new byte[bus.Terminal.Width * bus.Terminal.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
            ["osi400/clearScreen"] = _ =>
            {
                _bus.Terminal.ClearScreen();
                return [];
            }
        };
    }

    /// <inheritdoc/>
    public abstract string Cpu { get; }

    /// <inheritdoc/>
    public abstract InstructionSet InstructionSet { get; }

    /// <inheritdoc/>
    public abstract DebugRegisters Registers { get; }

    /// <inheritdoc/>
    public abstract ProcessorCycle LastCycle { get; }

    /// <inheritdoc/>
    public abstract DebugFrame Frame { get; }

    /// <inheritdoc/>
    public abstract ushort ProgramCounter { get; set; }

    /// <inheritdoc/>
    public abstract int StackPointer { get; }

    /// <inheritdoc/>
    public abstract bool IsTakingInterrupt { get; }

    /// <inheritdoc/>
    public abstract int StackMask { get; }

    /// <inheritdoc/>
    public abstract IReadOnlyList<string> UsedRegisters { get; }

    /// <inheritdoc/>
    public abstract int? PointsTo(IsaRegister register, long value);

    /// <inheritdoc/>
    public abstract (ushort Target, int Length)? CallAt(ushort address);

    /// <inheritdoc/>
    public abstract string? Trap(ushort address);

    /// <inheritdoc/>
    public string ThreadName => "Model 400 CPU";

    /// <inheritdoc/>
    public bool Accelerated => false;

    /// <inheritdoc/>
    public int DefaultLoadAddress => 0x0200;

    /// <inheritdoc/>
    public Enum ProgramArea => Osi400MemoryArea.Ram;

    /// <inheritdoc/>
    public string ContractModel => "Osi400";

    /// <inheritdoc/>
    public virtual (string Name, ushort Start, int Length) MemoryScope => ("Page 0", 0, 256);

    /// <summary>
    ///  Gets the model name reported by the display.
    /// </summary>
    protected abstract string ModelName { get; }

    /// <summary>
    ///  Gets the model description shown in the hardware view.
    /// </summary>
    protected abstract string ModelDescription { get; }

    /// <summary>
    ///  Gets the model details shown in the hardware view.
    /// </summary>
    protected abstract string ModelDetails { get; }

    /// <inheritdoc/>
    public IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => [];

    /// <inheritdoc/>
    public bool InRom(ushort address) =>
        _bus.Area(address) is Osi400MemoryArea.Monitor or Osi400MemoryArea.UpperProm;

    /// <inheritdoc/>
    public void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 0 or > ushort.MaxValue || bytes.Length > 0x10000 - address)
        {
            throw new ArgumentException("Program must fit in the address space.");
        }

        _bus.Load((ushort)address, bytes);
    }

    /// <inheritdoc/>
    public void LoadSections(
        IReadOnlyList<(int Address, ReadOnlyMemory<byte> Bytes)> sections,
        IReadOnlyList<(int Address, int Size)> reserved) => _bus.LoadSections(sections, reserved);

    /// <summary>
    ///  Runs the machine for a duration.
    /// </summary>
    /// <param name="seconds">The number of seconds to run.</param>
    public void Boot(double seconds)
    {
        if (!(seconds is >= 0 and <= 60)) { throw new ArgumentException("bootSeconds must be from 0 to 60."); }
        RunCycles((int)(seconds * Osi400Timing.ClockHertz));
        while (!IsInstructionBoundary && !IsIdle) { StepCycle(); }
    }

    /// <inheritdoc/>
    public void AddSdkModules(DebugInfo debug, string? directory)
    {
        string root = directory is null ? SdkModules.RomDirectory : Path.GetFullPath(directory);
        string source = Path.Join(root, _monitorSource);
        if (!File.Exists(source)) { source = Path.Join(root, _monitorFolder, _monitorSource); }
        if (!File.Exists(source)) { return; }

        AssemblyResult result = Osi400SdkModules.AssembleMonitor(source, Cpu, _monitorOrigin, _monitorSymbols);
        ReadOnlySpan<byte> bytes = InputFirmware.Bytes(result, _monitorOrigin, Osi400Roms.PromSize);
        if (InputFirmware.Matches(this, (ushort)_monitorOrigin, bytes))
        {
            debug.Add(new SourceMapModule(result, _bus.Area((ushort)_monitorOrigin)));
        }
    }

    /// <inheritdoc/>
    public IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc/>
    public DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface != "visibleText") { return null; }
        SerialTerminal terminal = _bus.Terminal;
        return new(DebugMachines.Osi400, ModelName, "terminal", SerialTerminal.Columns, SerialTerminal.Rows, 0,
            TerminalRows(), "serialTerminalAscii", (terminal.CursorRow, terminal.CursorColumn));
    }

    /// <inheritdoc/>
    public JsonObject DisplayState(bool running)
    {
        SerialTerminal terminal = _bus.Terminal;
        return new JsonObject
        {
            ["machine"] = DebugMachines.Osi400,
            ["model"] = ModelName,
            ["columns"] = SerialTerminal.Columns,
            ["rows"] = TerminalRows().ToJsonArray(),
            ["cursor"] = new JsonObject { ["row"] = terminal.CursorRow, ["column"] = terminal.CursorColumn },
            ["cycles"] = CycleCount,
            ["video"] = VideoState(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray(),
            ["running"] = running
        };
    }

    /// <inheritdoc/>
    public JsonObject VideoState() => new()
    {
        ["width"] = _bus.Terminal.Width,
        ["height"] = _bus.Terminal.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    /// <inheritdoc/>
    public IReadOnlyList<string> Screens => DebugScreens.Monochrome;

    /// <inheritdoc/>
    public string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc/>
    public ReadOnlySpan<byte> RenderVideo()
    {
        _bus.Terminal.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc/>
    public (int Width, int Height) VideoSize => (_bus.Terminal.Width, _bus.Terminal.Height);

    /// <inheritdoc/>
    public IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", "Ohio Scientific Model 400", ModelDescription, ModelDetails),
        new("memory", "Memory",
            _bus.Area(0xFF00) == Osi400MemoryArea.UpperProm ? "1 KB RAM, 512 bytes of PROM" : "1 KB RAM, 256-byte PROM",
            "The 1 KB RAM is mirrored through $EFFF. The PROM at $FE00 is mirrored at $FF00 unless a second is fitted."),
        new("serial", "Serial", $"6850, {_configuration.BaudRate} baud",
            "A character-timed serial connection to an external 80x24 terminal."),
        new("pia", "Parallel interface", _configuration.Pia ? "6821 at $FD00" : "none",
            "Optional emulated PIA at the manual's $FDxx address; register mirroring and wiring are not independently verified.")
    ];

    /// <inheritdoc/>
    public void DeviceAction(IDevice device, string action, JsonObject args) =>
        throw new ArgumentException("The Model 400 has no removable devices.");

    private string[] TerminalRows()
    {
        string[] rows = new string[SerialTerminal.Rows];
        for (int row = 0; row < rows.Length; row++) { rows[row] = _bus.Terminal.Line(row); }
        return rows;
    }

    private JsonObject VideoFrame()
    {
        JsonObject video = VideoState();
        video["pixels"] = Convert.ToBase64String(RenderVideo());
        return video;
    }
}
