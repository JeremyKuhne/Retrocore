// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  The base of every debug target: it implements <see cref="IDebugTarget"/>, and is also the
///  <see cref="IDebugProcessor"/> its <see cref="Processor"/> returns, with abstract members for what each
///  target must give and virtual members holding the defaults, so a target overrides them and the compiler checks
///  every override's name and signature.
/// </summary>
internal abstract class DebugTargetBase : DisposableBase, IDebugTarget, IDebugProcessor
{
    /// <inheritdoc/>
    public abstract byte Peek(uint address);

    /// <inheritdoc/>
    public abstract Enum ReadArea(uint address);

    /// <inheritdoc/>
    public virtual Enum WriteArea(uint address) => ReadArea(address);

    /// <inheritdoc/>
    public virtual Dictionary<object, bool>? Findings => null;

    /// <inheritdoc/>
    public abstract string ThreadName { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This target's CPU alone; a machine with another processor overrides it.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<IDebugProcessor> Processors => _ownProcessor ??= [this];

    private IDebugProcessor[]? _ownProcessor;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A target that <see cref="HostsBasic"/> lists its BASIC, read from the BASIC members it overrides here.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<ILanguageRuntime> Runtimes =>
        HostsBasic ? _basicRuntimes ??= [new TargetBasicRuntime(this)] : [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Forwards to this class's input members (<see cref="Key"/>, <see cref="MaximumKey"/> and the rest), which
    ///   targets override.
    ///  </para>
    /// </remarks>
    public virtual IInputService Input => _input ??= new TargetInput(this);

    private TargetInput? _input;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Forwards to this class's device members (<see cref="InstalledDevices"/>, <see cref="Hardware"/> and the
    ///   rest), which targets override.
    ///  </para>
    /// </remarks>
    public virtual IDeviceService Devices => _devices ??= new TargetDevices(this);

    private TargetDevices? _devices;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Forwards to this class's program members (<see cref="Load"/>, <see cref="AddSdkModules"/> and the rest),
    ///   which targets override.
    ///  </para>
    /// </remarks>
    public virtual IProgramService Program => _program ??= new TargetProgram(this);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The target's own <see cref="Program"/>.
    ///  </para>
    /// </remarks>
    public virtual IProgramLoader? Loader => Program;

    private TargetProgram? _program;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One display, forwarding to this class's video members (<see cref="RenderVideo"/>, <see cref="Screens"/>
    ///   and the rest), which targets override.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<IDisplay> Displays => _displays ??= [new TargetDisplay(this)];

    private IDisplay[]? _displays;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One source, forwarding to this class's <see cref="TakeAudio()"/> members, which targets override.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<IAudioOutput> Audio => _audio ??= [new TargetAudio(this)];

    private IAudioOutput[]? _audio;

    /// <summary>
    ///  Gets whether the machine can host a BASIC the debugger knows, whether or not one is in memory now, so that
    ///  <see cref="Runtimes"/> lists it; a target that can overrides its BASIC members.
    /// </summary>
    public virtual bool HostsBasic => false;

    private ILanguageRuntime[]? _basicRuntimes;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's memory as this CPU reads it, under the name <c>cpu</c> that expressions use for it.
    ///  </para>
    /// </remarks>
    public virtual IAddressSpace Memory => _memory ??= new ProcessorAddressSpace(this, "cpu", "The CPU's memory");

    private IAddressSpace? _memory;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This CPU's memory, then <see cref="Banks"/>.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<IAddressSpace> AddressSpaces => [Memory, .. Banks];

    /// <inheritdoc/>
    public virtual IDebugTarget Machine => this;

    /// <inheritdoc/>
    public virtual IDebugProcessor ActiveProcessor => this;

    /// <inheritdoc/>
    public abstract string Cpu { get; }

    /// <inheritdoc/>
    public abstract InstructionSet InstructionSet { get; }

    /// <inheritdoc/>
    public virtual bool HasPorts => false;

    /// <inheritdoc/>
    public abstract DebugRegisters Registers { get; }

    /// <inheritdoc/>
    public abstract ProcessorCycle LastCycle { get; }

    /// <inheritdoc/>
    public abstract DebugFrame Frame { get; }

    /// <inheritdoc/>
    public abstract uint ProgramCounter { get; set; }

    /// <inheritdoc/>
    public virtual int StackPointer => Frame.StackPointer;

    /// <inheritdoc/>
    public abstract bool IsInstructionBoundary { get; }

    /// <inheritdoc/>
    public virtual bool IsTakingInterrupt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The instruction set's address mask, as a stack pointer as wide as an address wraps within the address space;
    ///   a target whose stack pointer is narrower, as the 6502's page-one stack, overrides it.
    ///  </para>
    /// </remarks>
    public virtual int StackMask => (int)InstructionSet.AddressMask;

    /// <inheritdoc/>
    public virtual int InstructionSteps => 64;

    /// <inheritdoc/>
    public abstract bool InInstruction { get; }

    /// <inheritdoc/>
    public virtual bool IsIdle => false;

    /// <inheritdoc/>
    public virtual bool IsWaiting => IsIdle;

    /// <inheritdoc/>
    public virtual bool IsHeld => false;

    /// <inheritdoc/>
    public abstract ulong CycleCount { get; }

    /// <inheritdoc/>
    public abstract IMachineClock Clock { get; }

    /// <inheritdoc/>
    public abstract IMemoryInspection MemoryInspection { get; }

    /// <inheritdoc/>
    public virtual int ClockHertz => Clock.ReferenceHertz;

    /// <inheritdoc/>
    public virtual ulong MachineTicks => Clock.Ticks;

    /// <inheritdoc/>
    public virtual double MachineHertz => Clock.TicksPerSecond.Hertz;

    /// <inheritdoc/>
    public virtual bool HasOwnMachineClock => MachineHertz != ClockHertz;

    /// <inheritdoc/>
    public virtual int CyclesWithin(ulong ticks, int maximum) => Clock.CyclesWithin(ticks, maximum);

    /// <inheritdoc/>
    public virtual void RunWithinMachineTicks(ulong ticks, int maximum) => RunCycles(CyclesWithin(ticks, maximum));

    /// <inheritdoc/>
    public abstract bool Accelerated { get; }

    /// <inheritdoc/>
    public abstract IDebugCallStack CallStack { get; }

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public abstract int DefaultLoadAddress { get; }

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public abstract Enum ProgramArea { get; }

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public abstract string ContractModel { get; }

    /// <inheritdoc/>
    public abstract IReadOnlyList<string> UsedRegisters { get; }

    /// <inheritdoc/>
    public abstract (string Name, ushort Start, int Length) MemoryScope { get; }

    /// <inheritdoc/>
    public virtual IReadOnlyList<DebugRegion> Regions =>
        [new(MemoryScope.Name, MemoryScope.Start, MemoryScope.Length, "ram")];

    /// <inheritdoc/>
    public virtual string KindAt(uint address)
    {
        IMemoryInspection memory = MemoryInspection;
        return IDebugTarget.KindName(memory.KindAt(address), memory.IsVideo(memory.ReadArea(address)));
    }

    /// <inheritdoc/>
    public virtual string KindOf(Enum area) =>
        IDebugTarget.KindName(MemoryInspection.KindOf(area), MemoryInspection.IsVideo(area));

    /// <summary>
    ///  Gets the storage memory references can name directly, whatever the memory map, such as the IIe's
    ///  auxiliary RAM; none on a machine whose addresses each have one home. <see cref="AddressSpaces"/> lists them
    ///  after the CPU's memory.
    /// </summary>
    public virtual IReadOnlyList<DebugMemoryBank> Banks => [];

    /// <inheritdoc/>
    public virtual IReadOnlyList<DebugChip> Chips => [];

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public abstract int MaximumKey { get; }

    /// <summary>
    ///  Reads a byte of BASIC's memory, as <see cref="IBasicRuntime.Memory"/> does: what the CPU reads, unless the
    ///  machine says otherwise.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public virtual byte BasicPeek(ushort address) => Peek(address);

    /// <summary>
    ///  Writes a byte of BASIC's memory, as <see cref="BasicPeek"/> reads it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public virtual void BasicPoke(ushort address, byte value) => Poke(address, value);

    /// <summary>
    ///  Gets the machine's BASIC, or null while it sees none in memory that the debugger knows, as the Apple III
    ///  before SOS loads Business BASIC from its disk.
    /// </summary>
    public virtual BasicDialect? Basic => null;

    /// <inheritdoc cref="IBasicRuntime.HasSource"/>
    public virtual bool HasBasicSource => BasicRom is not null;

    /// <inheritdoc cref="IBasicRuntime.BootSeconds"/>
    public virtual double BasicBootSeconds => 10;

    /// <inheritdoc cref="IBasicRuntime.PressesReturnForPrompt"/>
    public virtual bool PressesReturnForPrompt => true;

    /// <inheritdoc cref="IBasicRuntime.Rom"/>
    public virtual BasicRom? BasicRom => null;

    /// <inheritdoc cref="IBasicRuntime.PagedIn"/>
    public virtual bool BasicPagedIn => true;

    /// <inheritdoc cref="IBasicRuntime.RomInMemory"/>
    public virtual bool BasicRomInMemory => false;

    /// <inheritdoc cref="IBasicRuntime.InDirectMode"/>
    public virtual bool BasicInDirectMode =>
        Basic is not { } dialect || dialect.InDirectMode(new TargetBasicMemory(this));

    /// <inheritdoc cref="IBasicRuntime.AwayMessage"/>
    public virtual string? BasicAwayMessage => null;

    /// <inheritdoc cref="IBasicRuntime.CurrentLine"/>
    public virtual int BasicCurrentLine => Basic is { } dialect
        ? Peek((ushort)dialect.Pointers.CurrentLine) | (Peek((ushort)(dialect.Pointers.CurrentLine + 1)) << 8)
        : 0;

    /// <inheritdoc cref="IBasicRuntime.StatementStart"/>
    public virtual (int Line, int Address)? BasicStatementStart(ushort pc) =>
        BasicRom is { } rom && pc == rom.Gone ? (BasicCurrentLine, BasicTextPointer + 1) : null;

    /// <inheritdoc cref="IBasicRuntime.Gosubs"/>
    public virtual IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs => null;

    /// <inheritdoc cref="IBasicRuntime.Calls"/>
    public virtual IReadOnlyList<(int Line, int TextPointer, string Kind)>? BasicCalls => null;

    /// <inheritdoc cref="IBasicRuntime.TextPointer"/>
    public virtual int BasicTextPointer => 0;

    /// <inheritdoc cref="IBasicRuntime.Stack"/>
    public virtual int BasicStack => 0;

    /// <inheritdoc cref="IBasicRuntime.LiveStack"/>
    public virtual int BasicLiveStack => 0;

    /// <inheritdoc cref="IBasicRuntime.ForSize"/>
    public virtual int BasicForSize => 0;

    /// <inheritdoc cref="IBasicRuntime.GosubSize"/>
    public virtual int BasicGosubSize => 5;

    /// <inheritdoc cref="IBasicRuntime.Error"/>
    public virtual (int Code, string Message, bool Handled) BasicError() => (0, "error", false);

    /// <inheritdoc cref="IBasicRuntime.SetStatement"/>
    public virtual void SetBasicStatement(int line, int textPointer) =>
        throw new NotSupportedException("This machine has no BASIC.");

    /// <inheritdoc cref="IBasicRuntime.InRom"/>
    public virtual bool InRom(uint address) => false;

    /// <inheritdoc cref="IBasicRuntime.EnterPrompt"/>
    public virtual void EnterBasicPrompt(BasicRom rom) => throw new NotSupportedException("This machine has no BASIC.");

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A register at least as wide as an address points into the address space, masked to the instruction set's
    ///   address width; a narrower one points nowhere. A target whose registers hold addresses another way overrides
    ///   it.
    ///  </para>
    /// </remarks>
    public virtual int? PointsTo(IsaRegister register, long value) =>
        register.Bits >= InstructionSet.AddressBits ? (int)(value & InstructionSet.AddressMask) : null;

    /// <inheritdoc/>
    public abstract bool StepCycle();

    /// <inheritdoc/>
    public virtual void RunCycles(int cycles)
    {
        for (int count = 0; count < cycles; count++) { StepCycle(); }
    }

    /// <inheritdoc/>
    public abstract (uint Target, int Length)? CallAt(uint address);

    /// <inheritdoc/>
    public abstract string? Trap(uint address);

    /// <inheritdoc/>
    public virtual (string Name, byte Number)? SystemCall(uint address) => null;

    /// <inheritdoc/>
    public virtual string? DescribeSystemCall(uint address) => null;

    /// <inheritdoc/>
    public virtual bool HasBeam => false;

    /// <inheritdoc/>
    public virtual void SetBeamBreaks(IReadOnlyCollection<int> positions)
    {
    }

    /// <inheritdoc/>
    public virtual int? CycleBreak() => null;

    /// <inheritdoc/>
    public abstract void Poke(uint address, byte value);

    /// <inheritdoc/>
    public abstract bool CanPoke(uint address);

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public virtual ICharacterSet? CharacterSet => null;

    /// <summary>
    ///  Reads memory through an Apple III extended address, as an indirect access through zero page with that X-byte
    ///  would; a machine without extended addressing reads the address as mapped now.
    /// </summary>
    /// <param name="xByte">The X-byte; without bit 7, the address as mapped now.</param>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    public virtual byte PeekFar(byte xByte, uint address) => Peek(address);

    /// <summary>
    ///  Writes memory through an Apple III extended address.
    /// </summary>
    /// <param name="xByte">The X-byte; without bit 7, the address as mapped now.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    public virtual void PokeFar(byte xByte, uint address, byte value) => Poke(address, value);

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public abstract void Load(int address, ReadOnlySpan<byte> bytes);

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public abstract void AddSdkModules(DebugInfo debug, string? directory);

    /// <inheritdoc cref="IProgramService.AddLoadedModules"/>
    public virtual bool AddLoadedModules(DebugInfo debug) => false;

    /// <inheritdoc cref="IProgramLoader.CollapsesMacros"/>
    public virtual bool CollapsesMacros(AssemblyDialect? dialect) => dialect == AssemblyDialect.Macro10;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public abstract IReadOnlyList<HardwareRow> Hardware();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Puts together <see cref="MachineState"/>, the main display's <see cref="ScreenState"/>, the devices'
    ///   <see cref="DeviceState"/> and <see cref="SoundState"/>, in that order, then <c>displays</c> (each of
    ///   <see cref="Displays"/>: its <c>id</c>, <c>name</c> and <c>kind</c>, and for all but the main one its
    ///   <see cref="IDisplay.State"/>) and <c>running</c>.
    ///  </para>
    /// </remarks>
    public virtual JsonObject DisplayState(bool running)
    {
        JsonObject state = MachineState();
        MoveInto(state, ScreenState());
        MoveInto(state, DeviceState());
        if (SoundState is { } sound)
        {
            state["sound"] = sound;
        }

        state["displays"] = DisplayEntries.Create(Displays);
        state["running"] = running;
        return state;

        static void MoveInto(JsonObject state, JsonObject part)
        {
            foreach (string key in part.Select(pair => pair.Key).ToArray())
            {
                JsonNode? value = part[key];
                part.Remove(key);
                state[key] = value;
            }
        }
    }

    /// <summary>
    ///  Gets the machine-wide part of <see cref="DisplayState"/>: the <c>machine</c>'s id, its <c>model</c> or
    ///  video <c>standard</c> where it has one, its <c>cycles</c>, and any other state of the whole machine, such as
    ///  whether it is powered off.
    /// </summary>
    /// <returns>A new object.</returns>
    public abstract JsonObject MachineState();

    /// <inheritdoc/>
    public IDebugProcessor Processor => this;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The <c>model</c> of <see cref="MachineState"/>.
    ///  </para>
    /// </remarks>
    public virtual string? MachineModel =>
        MachineState()["model"] is JsonValue model && model.TryGetValue(out string? text) ? text : null;

    /// <inheritdoc cref="IDisplay.State"/>
    public abstract JsonObject ScreenState();

    /// <inheritdoc cref="IDeviceService.State"/>
    public virtual JsonObject DeviceState() => [];

    /// <summary>
    ///  Gets the <c>sound</c> part of <see cref="DisplayState"/>, the sound mode the panel shows, such as
    ///  <c>speaker</c> or <c>off</c>; null for a machine without sound.
    /// </summary>
    public virtual JsonNode? SoundState => null;

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   By default only <c>visibleText</c>, and only where <see cref="ScreenState"/> gives the screen's text as
    ///   <c>rows</c>, as the debugger's display shows it: those rows, decoded as <c>displayRows</c>, with its
    ///   <c>columns</c>, or the longest row's length.
    ///  </para>
    /// </remarks>
    public virtual DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface != "visibleText") { return null; }
        JsonObject screen = ScreenState();
        if (screen["rows"] is not JsonArray { Count: > 0 } rows) { return null; }
        string[] text = [.. rows.Select(row => row is JsonValue value && value.TryGetValue(out string? line) ? line : "")];
        JsonObject machine = MachineState();
        int columns = screen.Int("columns") ?? text.Max(line => line.Length);
        return new(machine.String("machine") ?? "", machine.String("model"), "text", columns, text.Length, 0, text, "displayRows");
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public virtual JsonObject? VideoState() => ScreenState().Object("video")?.DeepClone().AsObject();

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public abstract IReadOnlyList<string> Screens { get; }

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public abstract string Screen { get; set; }

    /// <inheritdoc cref="IDisplay.Render"/>
    public abstract ReadOnlySpan<byte> RenderVideo();

    /// <inheritdoc cref="IDisplay.Size"/>
    public abstract (int Width, int Height) VideoSize { get; }

    /// <inheritdoc cref="IDisplay.Name"/>
    public virtual string DisplayName => "Screen";

    /// <inheritdoc cref="IDisplay.Kind"/>
    public virtual DisplayKind DisplayKind => DisplayKind.Raster;

    /// <inheritdoc/>
    public virtual JsonObject DisplayFrame(bool running)
    {
        JsonObject frame = DisplayState(running);
        if (frame["video"] is JsonObject video) { video["pixels"] = Convert.ToBase64String(RenderVideo()); }
        DisplayEntries.AddPixels(frame, Displays);
        return frame;
    }

    /// <inheritdoc cref="IAudioOutput.Take()"/>
    public virtual JsonObject? TakeAudio() => TakeAudio(out PcmBlock block) ? block.ToJson() : null;

    /// <inheritdoc cref="IAudioOutput.Take(out PcmBlock)"/>
    public virtual bool TakeAudio(out PcmBlock block)
    {
        block = default;
        return false;
    }

    /// <inheritdoc cref="IInputService.Key"/>
    public abstract bool Key(int code);

    /// <inheritdoc cref="IInputService.SupportsGuestInput"/>
    public virtual bool SupportsGuestInput => false;

    /// <inheritdoc cref="IInputService.WaitingForInput"/>
    public virtual GuestInputPath? WaitingForInput() => null;

    /// <inheritdoc cref="IInputService.PendingKeys"/>
    public virtual int? PendingKeys => null;

    /// <inheritdoc cref="IInputService.SetConsoleSink"/>
    public virtual bool SetConsoleSink(string name, Action<byte>? sink) => false;

    /// <inheritdoc cref="IInputService.SetFastIo"/>
    public virtual bool SetFastIo(bool enabled) => !enabled;

    /// <inheritdoc cref="IInputService.TypingPace"/>
    public virtual (ulong Key, ulong Line)? TypingPace => null;

    /// <inheritdoc/>
    public abstract void Reset();

    /// <inheritdoc/>
    public virtual bool TakeResetStop() => false;

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public abstract IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public abstract IEnumerable<(string Event, JsonObject Body)> StatusEvents();

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public abstract IReadOnlyList<IDevice> InstalledDevices { get; }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public abstract void DeviceAction(IDevice device, string action, JsonObject args);

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public virtual void HardwareAction(string id, string action, JsonObject args) =>
        throw new ArgumentException($"The {id} hardware cannot be changed while the machine runs.");

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public virtual JsonObject? Cards() => null;

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public virtual IEnumerable<string> RestoreCards(JsonObject cards) => [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Lets go of nothing; a target that holds something outside the machine, such as a thread reading game
    ///   controllers, overrides this to let go of it.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
    }
}
