// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Hosting.Roms;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The base of every debug target: it implements <see cref="IDebugTarget"/>, and is also the
///  <see cref="IDebugProcessor"/> its <see cref="Processor"/> returns (<see cref="DebugProcessorBase"/>), with abstract
///  members for what each target must give and virtual members holding the defaults, so a target overrides them and
///  the compiler checks every override's name and signature.
/// </summary>
internal abstract class DebugTargetBase : DebugProcessorBase, IDebugTarget, IRomHost
{
    /// <summary>
    ///  Gets the ROMs that the machine and what is in it have from the ROM library, or null when the launch names its ROMs
    ///  the old way.
    /// </summary>
    internal LibraryRoms? Library { get; init; }

    /// <inheritdoc/>
    public virtual RomCatalog? RomCatalog => Library?.Catalog;

    /// <inheritdoc/>
    public virtual IReadOnlyList<RomSelection> RomSelections => Library?.Selections ?? [];

    /// <summary>
    ///  Gets the Machine view's row for the machine's own ROMs.
    /// </summary>
    /// <param name="text">What they are, when they don't come from the library.</param>
    /// <param name="origin">Where they come from, when they don't come from the library.</param>
    /// <returns>The row.</returns>
    protected HardwareRow RomRow(string text, string origin) => RomSelections is [RomSelection board, ..]
        ? new("rom", "ROM", LibraryRoms.Describe(board), LibraryRoms.Origin)
        : new("rom", "ROM", text, origin);

    /// <summary>
    ///  Gets the Machine view's row for ROMs of more than one piece of hardware, such as a board's and its cards'.
    /// </summary>
    /// <param name="id">The row's id.</param>
    /// <param name="label">Its label.</param>
    /// <param name="text">What they are, when they don't come from the library.</param>
    /// <param name="origin">Where they come from, when they don't come from the library.</param>
    /// <returns>The row.</returns>
    private protected HardwareRow RomRow(string id, string label, string text, string origin) => RomSelections.Count == 0
        ? new(id, label, text, origin)
        : new(id, label, string.Join("; ", RomSelections.Select(LibraryRoms.Describe)), LibraryRoms.Origin);

    /// <summary>
    ///  Adds the sources of the ROMs that SDK folders built to a session's debug information, which are to be ahead of the
    ///  SDK's own.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="partsOf">Gets where the debugger sees a chip, by its hardware's id and its socket's.</param>
    private protected void AddFolderModules(DebugInfo debug, Func<string, string, IEnumerable<RomChipPart>> partsOf)
    {
        foreach (RomSelection roms in RomSelections)
        {
            RomFolderModules.Add(debug, roms, chip => partsOf(roms.Hardware.Id, chip.Socket.Id));
        }
    }

    /// <summary>
    ///  Finds the source of a ROM that an SDK folder built, for what the debugger takes from a ROM by name, such as BASIC's
    ///  thread.
    /// </summary>
    /// <param name="names">The names it is to have.</param>
    /// <returns>The first with all of them, or null.</returns>
    private protected AssemblyResult? FolderSource(params ReadOnlySpan<string> names)
    {
        foreach (AssemblyResult source in RomSelections.SelectMany(RomFolderModules.SourcesOf))
        {
            bool hasAll = true;
            foreach (string name in names) { hasAll &= source.Symbols.ContainsKey(name); }
            if (hasAll) { return source; }
        }

        return null;
    }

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
    public override IProgramLoader? Loader => Program;

    private TargetProgram? _program;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One display, forwarding to this class's video members (<see cref="RenderVideo"/>, <see cref="Screens"/>
    ///   and the rest), which targets override.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<IDisplay> Displays => _displays ??= [new TargetDisplay(this)];

    /// <inheritdoc/>
    public virtual IDisplay StartDisplay => Displays[0];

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
    private TargetBasicMemory? _basicMemory;

    /// <summary>
    ///  Gets a reusable BASIC memory view over this target.
    /// </summary>
    internal TargetBasicMemory BasicMemory => _basicMemory ??= new(this);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This CPU's memory, then <see cref="Banks"/>.
    ///  </para>
    /// </remarks>
    public virtual IReadOnlyList<IAddressSpace> AddressSpaces => [Memory, .. Banks];

    /// <inheritdoc/>
    public virtual IDebugProcessor ActiveProcessor => this;

    /// <inheritdoc/>
    public abstract ulong CycleCount { get; }

    /// <inheritdoc/>
    public virtual int LineCycles => 1;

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

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public abstract int DefaultLoadAddress { get; }

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public abstract Enum ProgramArea { get; }

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public abstract string ContractModel { get; }

    /// <inheritdoc/>
    public override string KindAt(uint address)
    {
        IMemoryInspection memory = MemoryInspection;
        return IDebugTarget.KindName(memory.KindAt(address), memory.IsVideo(memory.ReadArea(address)));
    }

    /// <summary>
    ///  Gets the storage memory references can name directly, whatever the memory map, such as the IIe's
    ///  auxiliary RAM; none on a machine whose addresses each have one home. <see cref="AddressSpaces"/> lists them
    ///  after the CPU's memory.
    /// </summary>
    public virtual IReadOnlyList<DebugMemoryBank> Banks => [];

    /// <inheritdoc cref="IDeviceService.Chips"/>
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
    ///  Reads a byte of a RAM bank as BASIC reads its variables there, as <see cref="IBasicMemory.ReadBank"/> does:
    ///  by default what <see cref="BasicPeek"/> reads.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public virtual byte BasicPeekBank(int bank, ushort address) => BasicPeek(address);

    /// <summary>
    ///  Writes a byte of a RAM bank, as <see cref="BasicPeekBank"/> reads it.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public virtual void BasicPokeBank(int bank, ushort address, byte value) => BasicPoke(address, value);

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

    /// <inheritdoc cref="IBasicRuntime.PromptKey"/>
    public virtual char BasicPromptKey(BasicDialect? dialect) => '\r';

    /// <inheritdoc cref="IBasicRuntime.Place"/>
    public virtual ushort BasicPlace(ushort pc) => pc;

    /// <inheritdoc cref="IBasicRuntime.Rom"/>
    public virtual BasicRom? BasicRom => null;

    /// <inheritdoc cref="IBasicRuntime.PagedIn"/>
    public virtual bool BasicPagedIn => true;

    /// <inheritdoc cref="IBasicRuntime.ProgramPagedIn"/>
    public virtual bool BasicProgramPagedIn => true;

    /// <inheritdoc cref="IBasicRuntime.ProgramMoves"/>
    public virtual bool BasicProgramMoves => false;

    /// <inheritdoc cref="IBasicRuntime.RomInMemory"/>
    public virtual bool BasicRomInMemory => false;

    /// <inheritdoc cref="IBasicRuntime.InDirectMode"/>
    public virtual bool BasicInDirectMode =>
        Basic is not { } dialect || dialect.InDirectMode(BasicMemory);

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

    /// <inheritdoc cref="IBasicRuntime.Scopes"/>
    public virtual IReadOnlyList<BasicScope>? BasicScopes => null;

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

    /// <inheritdoc cref="IBasicRuntime.Write"/>
    public virtual void WriteBasicProgram(BasicProgram program) => program.Write(BasicMemory);

    /// <inheritdoc cref="IBasicRuntime.EnterPrompt"/>
    public virtual void EnterBasicPrompt(BasicRom rom) => throw new NotSupportedException("This machine has no BASIC.");

    /// <inheritdoc/>
    public virtual void RunCycles(int cycles)
    {
        for (int count = 0; count < cycles; count++) { StepCycle(); }
    }

    /// <inheritdoc cref="IDisplay.HasBeam"/>
    public virtual bool HasBeam => false;

    /// <inheritdoc cref="IDisplay.BeamLines"/>
    public virtual int BeamLines => 0;

    /// <inheritdoc cref="IDisplay.FramesPerSecond"/>
    public virtual double FramesPerSecond => 0;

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

    /// <inheritdoc cref="IProgramService.LoadPoints"/>
    public virtual IReadOnlyList<uint> LoadPoints => [];

    /// <inheritdoc cref="IProgramLoader.CollapsesMacros"/>
    public virtual bool CollapsesMacros(AssemblyDialect? dialect) => dialect == AssemblyDialect.Macro10;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public abstract IReadOnlyList<HardwareRow> Hardware();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Puts together <see cref="MachineState"/>, the main display's <see cref="ScreenState"/>, the devices'
    ///   <see cref="DeviceState"/> and <see cref="SoundState"/>, in that order, then the front panel's
    ///   <see cref="MachinePanel.State"/> as <c>panel</c>, on a machine with one, <c>displays</c> (each of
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

        if (Panel is { } panel) { state["panel"] = panel.State(running); }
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

    /// <inheritdoc cref="IDisplay.ScanLines"/>
    public virtual int ScanLines => 0;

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

    /// <inheritdoc cref="IAudioOutput.Format"/>
    internal virtual (int Rate, int Channels)? AudioFormat => null;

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

    /// <inheritdoc cref="IDeviceService.Panel"/>
    public virtual MachinePanel? Panel => null;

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
