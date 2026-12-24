// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A (1981): a 3 MHz TMS 9900 with the 8 KB console ROM and 256 bytes of scratchpad RAM, three console
///  GROMs, a TMS9918A video display processor with 16 KB of its own memory, an SN76489 sound chip, the TMS 9901 with
///  the keyboard and joysticks, a cartridge port and the I/O port. With a TMS9918 it is the TI-99/4 (1979).
/// </summary>
/// <remarks>
///  <para>
///   The chips run together as <see cref="Ti99Console"/>, designed from TI's documents (docs/Ti99.md). Each
///   <see cref="StepCycle"/> is one processor step, an instruction or a sequence of several clocks (one clock
///   while HOLD keeps the processor off the bus), which the chips then catch up on; <see cref="Run"/> and the
///   machine's clock count processor clocks.
///  </para>
/// </remarks>
public sealed class Ti99Machine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IAudioSource, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Ti99MemoryArea>();
    private readonly Tmc0430[] _consoleGroms;

    /// <summary>
    ///  Creates the machine with its console ROM and GROMs and an empty cartridge port, as the power switch leaves it.
    /// </summary>
    /// <param name="roms">The console ROM and GROMs.</param>
    /// <param name="video">
    ///  The video display processor: the 9918A (NTSC), the 9929A for a PAL console, or the 9918 for a TI-99/4, which
    ///  has the 99/4's keyboard too.
    /// </param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException"><paramref name="video"/> is the 9928A, which no TI-99 has.</exception>
    public Ti99Machine(Ti99Roms roms, Tms9918Model video = Tms9918Model.Tms9918A)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (video is Tms9918Model.Tms9928A)
        {
            throw new ArgumentException("A TI-99 has a TMS9918, TMS9918A or TMS9929A.", nameof(video));
        }

        Tmc0430[] groms = new Tmc0430[Ti99Roms.ConsoleGroms];
        for (int number = 0; number < groms.Length; number++)
        {
            groms[number] = new(number, roms.Groms[number]);
        }

        _consoleGroms = groms;
        Console = new(roms.Rom.Span, groms, video);
        Video = new(Console.Bus.Video);
        Cs1Drive = new(Console.Cassette, second: false);
        Cs2Drive = new(Console.Cassette, second: true);
    }

    /// <summary>
    ///  Gets the console's chips.
    /// </summary>
    public Ti99Console Console { get; }

    /// <summary>
    ///  Gets the picture.
    /// </summary>
    public Ti99Video Video { get; }

    /// <summary>
    ///  Gets the cartridge in the cartridge port, or null for none.
    /// </summary>
    public Ti99Cartridge? Cartridge { get; private set; }

    /// <summary>
    ///  Plugs a cartridge into the cartridge port, or takes it out: its ROM (and its RAM) answers
    ///  <c>&gt;6000</c>-<c>&gt;7FFF</c> and its GROMs join the console's on the GROM lines. A cartridge is changed
    ///  with the power off, so the caller follows this with <see cref="PowerOn"/>, which makes the next step a RESET;
    ///  the monitor's search for the cartridge is the ROM code that runs after it. A machine not yet run needs none:
    ///  its first step is a RESET.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A new cartridge's GROMs start with their address counters at 0, which the console's GROMs need not share; the
    ///   monitor writes the address before it reads, which sets every GROM's counter together.
    ///  </para>
    /// </remarks>
    /// <param name="cartridge">The cartridge, or null to leave the port empty.</param>
    public void Insert(Ti99Cartridge? cartridge)
    {
        Cartridge = cartridge;
        Console.Bus.Cartridge = cartridge;
        Console.Bus.Groms = cartridge is null ? _consoleGroms : [.. _consoleGroms, .. cartridge.Groms];
    }

    /// <summary>
    ///  Gets the Peripheral Expansion System, on the I/O port or behind the Speech Synthesizer, or null for none.
    /// </summary>
    public Ti99ExpansionBox? ExpansionBox { get; private set; }

    /// <summary>
    ///  Connects the Peripheral Expansion System to the I/O port, or behind the Speech Synthesizer when one is
    ///  attached (<see cref="AttachSpeech"/>), or takes it off. The box is connected with the power off, so the
    ///  caller follows this with <see cref="PowerOn"/>, after whose RESET the console ROM searches the cards' DSRs;
    ///  a machine not yet run needs none.
    /// </summary>
    /// <param name="box">The box, or null for none.</param>
    public void Attach(Ti99ExpansionBox? box)
    {
        ExpansionBox = box;
        ConnectPort();
        DiskController = box?.Cards.OfType<Ti99DiskCard>().FirstOrDefault();
        Rs232Cards = box?.Cards.OfType<Ti99Rs232Card>().ToArray() ?? [];
    }

    /// <summary>
    ///  Gets whether the machine has the 32K memory expansion: the expansion box's card or the console's own
    ///  (<see cref="Ti99Bus.AddExpansionRam"/>).
    /// </summary>
    public bool HasMemoryExpansion =>
        !Console.Bus.ExpansionRam.IsEmpty || ExpansionBox?.MemoryExpansion is not null;

    /// <summary>
    ///  Gets the Speech Synthesizer on the I/O port, or null for none.
    /// </summary>
    public Ti99SpeechSynthesizer? Speech { get; private set; }

    /// <summary>
    ///  Plugs the Speech Synthesizer into the I/O port, with the expansion box, if any, behind it, or takes it off.
    ///  As with <see cref="Attach"/>, the caller follows this with <see cref="PowerOn"/>.
    /// </summary>
    /// <param name="speech">The module, or null for none.</param>
    public void AttachSpeech(Ti99SpeechSynthesizer? speech)
    {
        Speech?.Through = null;
        Speech = speech;
        ConnectPort();
    }

    // The module plugs into the console and the box's cable into the module.
    private void ConnectPort()
    {
        Speech?.Through = ExpansionBox;
        ITi99IoPort? port = (ITi99IoPort?)Speech ?? ExpansionBox;
        Console.Bus.IoPort = port;

        // The box's INTA goes with it.
        Console.ExternalInterrupt = port?.Interrupt ?? false;
    }

    /// <summary>
    ///  Gets the expansion box's disk controller card, or null for none.
    /// </summary>
    public Ti99DiskCard? DiskController { get; private set; }

    /// <summary>
    ///  Gets the expansion box's RS232 cards in slot order, or none.
    /// </summary>
    public IReadOnlyList<Ti99Rs232Card> Rs232Cards { get; private set; } = [];

    /// <summary>
    ///  Gets CS1's cassette recorder.
    /// </summary>
    public Ti99CassetteDrive Cs1Drive { get; }

    /// <summary>
    ///  Gets CS2's cassette recorder.
    /// </summary>
    public Ti99CassetteDrive Cs2Drive { get; }

    /// <summary>
    ///  Gets the devices: the cassette recorders, CS1 and CS2, then the disk controller's drives, DSK1 first, when the
    ///  expansion box has the card, then the RS232 cards' serial ports, by the cards' slots. The cartridge is
    ///  <see cref="Insert"/>'s, and the expansion box <see cref="Attach"/>'s.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        Cs1Drive,
        Cs2Drive,
        .. DiskController?.Drives ?? [],
        .. DiskController?.HardDrives ?? [],
        .. Rs232Cards.SelectMany(card => card.Ports).Select(port => port.Device),
        .. Rs232Cards.SelectMany(card => card.Ports).Select(port => port.Printer?.Port.Device).OfType<IDevice>()
    ];

    /// <summary>
    ///  Gets nothing: a step is a whole instruction or sequence, not one bus cycle. <see cref="Ti99Bus.Trace"/> lists
    ///  the memory cycles steps make.
    /// </summary>
    public ProcessorCycle LastCycle => default;

    /// <summary>
    ///  Runs one processor step and the clocks it took on the other chips.
    /// </summary>
    public void StepCycle() => Console.Step();

    /// <summary>
    ///  Runs steps until at least a number of processor clocks have passed.
    /// </summary>
    /// <param name="cycles">The processor clocks.</param>
    public void Run(ulong cycles) => Console.Run(cycles);

    /// <summary>
    ///  Runs to the end of the instruction, or of the RESET, LOAD or interrupt sequence, or one pass of the idle state;
    ///  while HOLD keeps the processor off the bus, steps until it reaches one of those or the budget runs out.
    /// </summary>
    /// <param name="maximumCycles">The most processor clocks to run.</param>
    /// <returns>What the step reached and the clocks it took.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 128)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Console.Processor.Clocks;
        while (true)
        {
            StepStop stop = Console.Step();
            ulong cycles = Console.Processor.Clocks - start;
            if (stop != StepStop.BudgetExhausted || cycles >= (ulong)maximumCycles)
            {
                return new() { Stop = stop, Cycles = cycles };
            }
        }
    }

    /// <summary>
    ///  Switches the console off and on, as far as this model goes: RESET reaches the processor, the TMS 9901 and the
    ///  video display processor, the scratchpad and any expansion RAM in the console are cleared, the sound chip
    ///  silenced, a cartridge with banks back in the one it comes up in, the expansion box's cards take it
    ///  (<see cref="Ti99ExpansionBox.PowerOn"/>) and the Speech Synthesizer its power-up clear. The console has no reset
    ///  button. The video display processor's memory, the GROMs' addresses, the tone periods and a pending LOAD are left
    ///  as they were.
    /// </summary>
    public void PowerOn()
    {
        Cartridge?.PowerOn();
        ExpansionBox?.PowerOn();
        Speech?.Synthesizer.PowerOn();
        Console.Typing.Clear();
        Console.Bus.Ram.Clear();
        Console.Bus.ExpansionRam.Clear();
        Console.Bus.Sound.SetAllAttenuations(0x0F);
        Console.Reset();
    }

    string IMachine.Id => "ti99-4a";

    ICpuDebugView IMachine.Cpu => Console.Processor;

    IVideoSource IMachine.Video => Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Console.Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)OfSelectedCard(Ti99Bus.AreaAt((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Ti99MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Console.Typing.Type(code);

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => Ti99Typing.MaximumCode;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <see cref="Ti99Typing"/> says which key each code types.
    ///  </para>
    /// </remarks>
    bool IKeyboard.Type(int code) => Console.Typing.Type(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Console.Typing.Pending;

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Console.Processor.Clocks;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz((int)Ti99Console.ProcessorHz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => (int)Ti99Console.ProcessorHz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.PowerOn;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.PowerOn, kind);
        PowerOn();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry
    {
        get
        {
            // A RESET not yet run leaves PC where it was, which may be the entry already.
            ReadOnlySpan<byte> rom = Console.Bus.Rom;
            return !Console.Processor.IsResetPending
                && IMachineLifecycle.AtEntry(Console.Processor, (rom[2] << 8) | rom[3]);
        }
    }

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Console.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Console.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Console.Audio.Flush();

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => OfSelectedCard(Ti99Bus.AreaAt((ushort)address));

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => OfSelectedCard(Ti99Bus.WriteAreaAt((ushort)address));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The cartridge's space is ROM only as far as its ROM's image reaches, and RAM where the board has RAM; the
    ///   DSR space is ROM only as far as the selected card's DSR ROM reaches, and what the card has there elsewhere:
    ///   registers or RAM; the memory expansion's space is RAM only where the card has some.
    ///  </para>
    /// </remarks>
    MemoryKind IMemoryInspection.KindAt(uint address)
    {
        if (Ti99Bus.AreaAt((ushort)address) is Ti99MemoryArea.Dsr)
        {
            return KindOnCard(address);
        }

        if (Ti99Bus.AreaAt((ushort)address) is Ti99MemoryArea.LowExpansion or Ti99MemoryArea.HighExpansion)
        {
            return IsExpansionRam(address) ? MemoryKind.Ram : MemoryKind.None;
        }

        if (Ti99Bus.AreaAt((ushort)address) is not Ti99MemoryArea.Cartridge)
        {
            return Kind(Ti99Bus.AreaAt((ushort)address));
        }

        if (IsCartridgeRam(address))
        {
            return MemoryKind.Ram;
        }

        return Cartridge?.Peek((ushort)address) is null ? MemoryKind.None : Kind(Ti99MemoryArea.Cartridge);
    }

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Ti99MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Ti99Bus.AreaAt((ushort)address) == Ti99MemoryArea.Scratchpad
            || IsCartridgeRam(address)
            || IsExpansionRam(address)
            || IsCardRam(address);

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException(
                $">{address:X4} is not the scratchpad, cartridge RAM, a card's RAM or the memory expansion.",
                nameof(address));
        }

        if (IsExpansionRam(address))
        {
            Span<byte> console = Console.Bus.ExpansionRam;
            if (console.IsEmpty)
            {
                ExpansionBox?.MemoryExpansion?.WriteMemory((ushort)address, value);
            }
            else
            {
                console[Ti99MemoryExpansion.OffsetOf((ushort)address)] = value;
            }

            return;
        }

        if (IsCartridgeRam(address))
        {
            Cartridge?.Poke((ushort)address, value);
            return;
        }

        if (IsCardRam(address))
        {
            ExpansionBox?.WriteMemory((ushort)address, value);
            return;
        }

        Console.Bus.Ram[(int)address & (Ti99Bus.RamSize - 1)] = value;
    }

    // Whether an address is in the memory expansion's RAM, >2000-3FFF and >A000-FFFF, where a Super AMS card may have a
    // page it has no RAM for.
    private bool IsExpansionRam(uint address) =>
        address <= 0xFFFF
            && Ti99MemoryExpansion.OffsetOf((ushort)address) >= 0
            && (!Console.Bus.ExpansionRam.IsEmpty
                || ExpansionBox?.MemoryExpansion?.Locate((ushort)address) >= 0);

    // What the selected card has at an address of the DSR space.
    private MemoryKind KindOnCard(uint address) => ExpansionBox?.Cards
        .Select(card => card.KindAt((ushort)address))
        .FirstOrDefault(kind => kind != MemoryKind.None) ?? MemoryKind.None;

    // Whether an address is in the RAM a selected card has in the DSR space, as some disk controllers do.
    private bool IsCardRam(uint address) =>
        address <= 0xFFFF
            && Ti99Bus.AreaAt((ushort)address) is Ti99MemoryArea.Dsr
            && KindOnCard(address) == MemoryKind.Ram;

    // Whether an address is in the cartridge's RAM, on the boards with any.
    private bool IsCartridgeRam(uint address) => Cartridge?.IsRam(address) == true;

    // The selected card's own area in the DSR space, which stays Dsr with no card selected.
    private Ti99MemoryArea OfSelectedCard(Ti99MemoryArea area) => area is Ti99MemoryArea.Dsr
        ? ExpansionBox?.Cards.FirstOrDefault(card => card.IsDsrSelected)?.DsrArea ?? area
        : area;

    // The memory expansion's space is RAM when the box has the card or the console its own. The DSR space is ROM while
    // a card's DSR is selected, for the whole area (KindAt narrows it to the ROM's image), and I/O while the Super AMS
    // card's registers are there. The speech areas are a device with the Speech Synthesizer on the port, and nothing
    // without it. The cartridge's is ROM when a cartridge with ROM is in, in any of its banks, whose peek reads the
    // selected one, and none otherwise; a cartridge's RAM in it is KindAt's. The sound chip, the video display
    // processor and the GROMs are the console's devices.
    private MemoryKind Kind(Ti99MemoryArea area) => area switch
    {
        Ti99MemoryArea.Cartridge => Cartridge?.RomBanks.Any(bank => !bank.IsEmpty) == true
            ? MemoryKind.Rom
            : MemoryKind.None,
        Ti99MemoryArea.Scratchpad => MemoryKind.Ram,
        Ti99MemoryArea.Rom => MemoryKind.Rom,
        Ti99MemoryArea.LowExpansion or Ti99MemoryArea.HighExpansion => HasMemoryExpansion
            ? MemoryKind.Ram
            : MemoryKind.None,
        Ti99MemoryArea.Dsr => ExpansionBox?.Cards.FirstOrDefault(card => card.IsDsrSelected) switch
        {
            Ti99AmsCard => MemoryKind.Io,
            { DsrRom.IsEmpty: false } => MemoryKind.Rom,
            _ => MemoryKind.None
        },
        Ti99MemoryArea.Rs232Dsr or Ti99MemoryArea.DiskDsr or Ti99MemoryArea.PcodeDsr =>
            OfSelectedCard(Ti99MemoryArea.Dsr) == area ? MemoryKind.Rom : MemoryKind.None,
        Ti99MemoryArea.Sound => MemoryKind.Io,
        Ti99MemoryArea.SpeechRead or Ti99MemoryArea.SpeechWrite => Speech is null ? MemoryKind.None : MemoryKind.Io,
        Ti99MemoryArea.VideoRead or Ti99MemoryArea.VideoWrite => MemoryKind.Io,
        Ti99MemoryArea.GromRead or Ti99MemoryArea.GromWrite => MemoryKind.Io,
        _ => MemoryKind.None
    };
}
