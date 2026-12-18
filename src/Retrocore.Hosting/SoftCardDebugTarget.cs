// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A Z80 card's Z80 as the debugger sees it, the Apple II's Z80 SoftCard's or the Apple III's SoftCard ///'s: its own
///  thread, registers and calls, and the Apple's memory through the card's address translation. Everything that is
///  the machine's, not the CPU's, is the Apple's.
/// </summary>
/// <remarks>
///  <para>
///   The session runs this view while the Z80 has the bus. Its calls are followed from the card's instruction
///   boundaries, so an instruction the Z80 finishes after handing the bus back still counts.
///  </para>
/// </remarks>
internal sealed class SoftCardDebugTarget : DebugTargetBase
{
    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly IZ80CardHost _host;
    private readonly Z80CallStack _calls;
    private DebugFrame? _before;
    private bool _fromWait;
    private byte _mode;
    private Z80Instruction _ran;
    private int _resets;
    private int _restarts;

    /// <summary>
    ///  Creates the view of a card.
    /// </summary>
    /// <param name="host">The Apple's target.</param>
    /// <param name="card">The card.</param>
    /// <param name="threadName">The Z80's thread's name.</param>
    /// <param name="description">The <c>z80</c> bank's description.</param>
    internal SoftCardDebugTarget(IZ80CardHost host, Z80Card card, string threadName, string description)
    {
        _host = host;
        Card = card;
        ThreadName = threadName;
        _calls = new(this);
        _restarts = card.Restarts;
        card.InstructionBoundary = Boundary;
        card.TStateStepped = TStateStepped;

        // The bank reads through whichever card is in, as a memory view kept open across a card's replacement does;
        // with none, it has no bytes.
        Bank = new(
            "z80",
            description,
            [SoftCardMemoryArea.Z80],
            [(0x0000, 0x10000)],
            address => host.InstalledZ80Card is { } current ? current.Peek(address) : null,
            (address, value) => host.InstalledZ80Card is { } current && PokeHost(host, current.Translate(address), value),
            Z80Isa.InstructionSet,
            address => host.InstalledZ80Card is { } current && host.Processor.CanPoke(current.Translate(address)));
    }

    // Writes a byte the Z80 reaches, or reports that ROM or I/O is there, so a write can roll back or stop part way.
    private static bool PokeHost(IZ80CardHost host, ushort address, byte value)
    {
        try
        {
            host.Processor.Poke(address, value);
            return true;
        }
        catch (ArgumentException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Gets the card.
    /// </summary>
    internal Z80Card Card { get; }

    /// <summary>
    ///  Gets the Z80's address space as a memory bank, which names it in references such as <c>z80:0x0100</c>.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    /// <summary>
    ///  Gets the T-states the Z80 has run, which its source lines' and calls' cycle counts are in. They stop while the
    ///  6502 has the bus.
    /// </summary>
    internal ulong TStates => Card.Processor.CycleCount;

    /// <summary>
    ///  Gets the T-states the instruction at the boundary has already run, while WAIT held its opcode fetch: its
    ///  fetch's first T-state and the wait states, which ran beside the 6502 after the Z80 gave it the bus.
    /// </summary>
    internal ulong HeldTStates => Card.HeldTStates;

    /// <summary>
    ///  Gets how many instructions and interrupt responses the Z80 has finished, in either CPU's steps, so a data
    ///  breakpoint its instruction hit is reported once that instruction ends, even beside the 6502.
    /// </summary>
    internal ulong Instructions { get; private set; }

    /// <summary>
    ///  Gets whether the last <see cref="StepCycle"/> ran a Z80 T-state, rather than only the 6502 finishing its
    ///  instruction while the Z80 waits for the bus.
    /// </summary>
    internal bool Stepped { get; private set; }

    // Each Z80 instruction boundary, whichever CPU's view is running: the instruction that ended, for the calls. After
    // a reset there is no instruction that ended, only a new start.
    private void Boundary(Z80Card card)
    {
        bool restarted = card.Restarts != _restarts;
        _restarts = card.Restarts;
        Forget();
        DebugFrame after = Frame;

        // A halted Z80's refresh fetches read the instruction after its HALT without running it.
        bool refresh = _fromWait && card.Processor.IsWaiting;
        if (!restarted && !refresh) { Instructions++; }
        if (_before is { } before && !refresh) { _calls.Complete(before, after, _ran); }
        Begin(after, card);
    }

    // Each T-state the Z80 runs, whichever CPU's view is running: the opcodes it fetches and whether it is taking an
    // interrupt, which tell what ran.
    private void TStateStepped(Z80Card card)
    {
        bool fetched = card.Processor.FetchedOpcode;
        _ran.Observe(card.Processor.IsTakingInterrupt, fetched, fetched ? card.Processor.LastCycle : default, _mode);
    }

    // Starts following what runs from a boundary.
    private void Begin(in DebugFrame at, Z80Card card)
    {
        _before = at;
        _fromWait = card.Processor.IsWaiting;
        _mode = card.Processor.Registers.InterruptMode;
        _ran = default;
    }

    // Forgets the Z80's calls once the card has reset it, or a reset has stopped it.
    private void Forget()
    {
        if (Card.Resets == _resets) { return; }
        _resets = Card.Resets;
        _calls.Reset();
        _before = null;
    }

    /// <summary>
    ///  Starts tracking the Z80's calls afresh from where it is, as a launched program's entry, so a call its first
    ///  instruction makes is on the stack.
    /// </summary>
    internal void Begin()
    {
        Forget();
        _calls.Reset();
        Begin(Frame, Card);
    }

    /// <inheritdoc/>
    public override string ThreadName { get; }

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle
    {
        get
        {
            // The Z80's memory accesses reach the Apple's memory through the card, so data breakpoints watch them there.
            ProcessorCycle cycle = Card.Processor.LastCycle;
            return cycle.Operation is BusOperation.Read or BusOperation.Write
                ? cycle with { Address = Card.Translate((ushort)cycle.Address) }
                : cycle;
        }
    }

    /// <inheritdoc/>
    public override DebugFrame Frame => Trs80DebugTarget.FrameOf(Card.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => Card.Processor.Registers.SP;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => Card.Processor.Registers.PC;
        set
        {
            Z80Registers registers = Card.Processor.Registers;
            registers.PC = (ushort)value;
            Card.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   WAIT holding the Z80 at its next opcode fetch, while the 6502 has the bus, is a boundary too, and stays one
    ///   once the Z80 is given the bus back, until it steps: nothing of that instruction has run past its fetch's first
    ///   T-state.
    ///  </para>
    /// </remarks>
    public override bool IsInstructionBoundary => Card.Processor.IsInstructionBoundary || Card.WaitingAtInstruction;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => Card.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A halted Z80 runs a refresh fetch every four T-states without leaving the instruction after its HALT.
    ///  </para>
    /// </remarks>
    public override bool IsIdle => Card.Processor.IsWaiting;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the 6502 has the bus, WAIT holds the Z80 at its next access, until the 6502 gives the bus back.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => !Card.OwnsBus && !Card.Running;

    /// <inheritdoc/>
    public override bool InInstruction => !IsInstructionBoundary;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Apple's cycles, at <see cref="ClockHertz"/>, as the machine's run budgets and stops count them; the Z80's
    ///   own are <see cref="TStates"/>.
    ///  </para>
    /// </remarks>
    public override ulong CycleCount => _host.CycleCount;

    /// <inheritdoc/>
    public override IMachineClock Clock => _host.Clock;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The host machine's, whose addresses <see cref="KindAt"/> translates the Z80's into.
    ///  </para>
    /// </remarks>
    public override IMemoryInspection MemoryInspection => _host.MemoryInspection;

    /// <inheritdoc/>
    public override int ClockHertz => _host.ClockHertz;

    /// <inheritdoc/>
    public override ulong MachineTicks => _host.MachineTicks;

    /// <inheritdoc/>
    public override double MachineHertz => _host.MachineHertz;

    /// <inheritdoc/>
    public override int CyclesWithin(ulong ticks, int maximum) => _host.CyclesWithin(ticks, maximum);

    /// <inheritdoc/>
    public override bool Accelerated => _host.Accelerated;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack
    {
        get
        {
            Forget();
            return _calls;
        }
    }

    /// <inheritdoc cref="IProgramService.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   CP/M's transient program area.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x0100;

    /// <inheritdoc cref="IProgramService.ProgramArea"/>
    public override Enum ProgramArea => SoftCardMemoryArea.Z80;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "SoftCard";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Apple's zero page, where CP/M passes registers to the 6502.
    ///  </para>
    /// </remarks>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Apple zero page", 0xF000, 256);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugMemoryBank> Banks => _host.Banks;

    /// <inheritdoc/>
    public override IDebugTarget Machine => _host;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => _host.MainDisplay.Monitors;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's displays, as its host gives them.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDisplay> Displays => _host.Displays;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's sound, as its host gives it.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IAudioOutput> Audio => _host.Audio;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _host.MainDisplay.Monitor;
        set => _host.MainDisplay.Monitor = value;
    }

    /// <inheritdoc/>
    public override byte Peek(uint address) => Card.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => SoftCardMemoryArea.Z80;

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is not ("AF" or "AF'") ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One T-state, part of the Apple's cycle, so the run can stop at an instruction that starts mid-cycle. While the
    ///   6502 finishes the instruction in which it gave the Z80 the bus, the Z80 waits and fetches nothing.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        ulong before = TStates;
        _host.StepTState();
        Stepped = TStates != before;
        return Stepped && Card.Processor.FetchedOpcode;
    }

    /// <summary>
    ///  Gets whether the next <see cref="StepCycle"/> starts an Apple cycle, in which the 6502 runs if the Z80 has given
    ///  the bus back.
    /// </summary>
    internal bool StartsHostCycle => _host.StartsCycle;

    /// <summary>
    ///  Gets the 6502's cycle in the last step, when it ran one beside the Z80; null when it was held.
    /// </summary>
    internal ProcessorCycle? HostCycle => _host.Stepped ? _host.Processor.LastCycle : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address)
    {
        byte opcode = Peek(address);
        return Z80CallStack.CallLength(opcode) switch
        {
            3 => ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3),
            1 => ((ushort)(opcode & 0x38), 1),
            _ => null
        };
    }

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    public override void Poke(uint address, byte value) => _host.Processor.Poke(Card.Translate((ushort)address), value);

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => _host.Processor.CanPoke(Card.Translate((ushort)address));

    /// <inheritdoc/>
    public override string KindAt(uint address) => _host.Processor.KindAt(Card.Translate((ushort)address));

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _host.Program.CharacterSet;

    /// <inheritdoc cref="IProgramService.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || bytes.Length > 0x10000 - address)
        {
            throw new ArgumentException("Program must fit in the Z80's 64K.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _host.Processor.Poke(Card.Translate((ushort)(address + index)), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
    }

    /// <inheritdoc/>
    public override bool HasBeam => _host.HasBeam;

    /// <inheritdoc/>
    public override void SetBeamBreaks(IReadOnlyCollection<int> positions) => _host.Processor.SetBeamBreaks(positions);

    /// <inheritdoc/>
    public override int? CycleBreak() => _host.Processor.CycleBreak();

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() => _host.Devices.Hardware();

    /// <inheritdoc/>
    public override JsonObject MachineState() => _host.MachineState();

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => _host.MainDisplay.State();

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => _host.Devices.State();

    /// <inheritdoc/>
    public override JsonNode? SoundState => _host.SoundState;

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    public override DebugTextSurface? ReadTextSurface(string surface) => _host.MainDisplay.ReadTextSurface(surface);

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject? VideoState() => _host.MainDisplay.Video();

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo() => _host.MainDisplay.Render();

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => _host.MainDisplay.Size;

    /// <inheritdoc cref="IAudioOutput.Take()"/>
    public override JsonObject? TakeAudio() => _host.MainAudio.Take();

    /// <inheritdoc cref="IAudioOutput.Take(out PcmBlock)"/>
    public override bool TakeAudio(out PcmBlock block) => _host.MainAudio.Take(out block);

    /// <inheritdoc cref="IInputService.Key"/>
    public override bool Key(int code) => _host.Input.Key(code);

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => _host.Input.MaximumKey;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's list, as its host gives it: the host's CPU first, then this Z80.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors => _host.Processors;

    /// <inheritdoc/>
    public override IDebugProcessor ActiveProcessor => _host.ActiveProcessor;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its <see cref="Bank"/>: the memory the Z80 sees through the card's address translation, such as <c>z80</c>,
    ///   which reads whichever card is installed, so a view kept open across a card's replacement goes on working.
    ///  </para>
    /// </remarks>
    public override IAddressSpace Memory => Bank;

    /// <inheritdoc/>
    public override IReadOnlyList<IAddressSpace> AddressSpaces => _host.AddressSpaces;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's languages, as its host gives them: each hosted by the machine's CPU, not this Z80.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<ILanguageRuntime> Runtimes => _host.Runtimes;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's keyboard and console, as its host gives them: all of it is the machine's, the Z80 sharing the
    ///   Apple's keyboard, so what the guest waits for is the machine CPU's wait.
    ///  </para>
    /// </remarks>
    public override IInputService Input => _host.Input;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's devices and hardware, as its host gives them.
    ///  </para>
    /// </remarks>
    public override IDeviceService Devices => _host.Devices;

    /// <inheritdoc/>
    public override void Reset() => _host.Reset();

    /// <inheritdoc/>
    public override bool TakeResetStop() => _host.TakeResetStop();

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests => _host.Devices.Requests;

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => _host.StatusEvents();

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _host.Devices.Installed;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args) =>
        _host.Devices.DeviceAction(device, action, args);

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args) =>
        _host.Devices.HardwareAction(id, action, args);

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public override JsonObject? Cards() => _host.Devices.Cards();

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public override IEnumerable<string> RestoreCards(JsonObject cards) => _host.Devices.RestoreCards(cards);
}
