// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Apple3;

/// <summary>
///  A caller-clocked Apple III, independent of UI and debugger protocols.
/// </summary>
/// <remarks>
///  <para>
///   Time runs on the 14.318 MHz master clock, kept in thousandths of a dot. A 1 MHz cycle takes 14.031 dots on
///   average: a line is 65 of them, one stretched by 2 dots (the Service Reference Manual's HPE freeze). A 2 MHz
///   cycle takes 7.516 dots (1.905 MHz), the average MAME measured on hardware, which folds in stretched cycles
///   and DRAM refresh. At 2 MHz with video on, the CPU drops to 1 MHz while the beam draws the visible part of a
///   visible line. The VIAs and the disk run at 14.318 MHz / 14 whatever the CPU does.
///  </para>
///  <para>
///   A frame is 262 lines of 912 dots, as the manual gives them (MAME uses 910): the first 192 lines are visible,
///   and in each the first 560 dots, 40 states of 14. Vertical blanking (lines 192-261) drives VIA 1's CB1 and
///   CB2, and screen blanking VIA 1's PB6.
///  </para>
///  <para>
///   The Apple III Plus (<see cref="IsPlus"/>) differs in its video: its sync ROM, 342-0145-A for 342-0030, draws an
///   interlaced picture when a switch on the back joins the ROM's field output to its field input (the
///   Service Reference Manual's sheet 5.9 and the Interlace Kit's instructions, which fit both to an Apple III). The
///   ROM's half for the first field reloads the vertical counter with 248, not the III's 250, and skips a line, 263
///   in all, and starts the vertical sync half a line later than the III's; it raises the field output as vertical
///   blanking starts. With the switch off that half is always in use, so every frame has 263
///   lines. The known dump has only that half: the second field is taken to have the III's 262 lines and sync, which
///   makes the 525 lines of an interlaced picture.
///  </para>
/// </remarks>
public sealed class Apple3Machine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    /// <summary>
    ///  The rate <see cref="SlotClockTicks"/> counts at: the slots' and VIAs' 14.318 MHz / 14, which is
    ///  1,022,727 3/11 Hz.
    /// </summary>
    public const double SlotClockHertz = 11_250_000 / 11.0;

    /// <summary>
    ///  How long a 1 MHz cycle, the longest, lasts, in thousandths of a dot: 912 / 65 dots.
    /// </summary>
    public const int SlowCycle = 14_031;

    private const int FastCycle = 7_516;
    private const int SlotClockTick = 14_000;       // 14 dots
    private const int LineLength = 912_000;
    private const int VisibleLength = 560_000;

    /// <summary>
    ///  The lines of the Apple III's frame, and of an interlaced picture's second field.
    /// </summary>
    internal const int FrameLines = 262;

    /// <summary>
    ///  The lines of the Apple III Plus's frame, and of an interlaced picture's first field.
    /// </summary>
    internal const int PlusFrameLines = 263;

    /// <summary>
    ///  How long the Apple III's frame lasts, in thousandths of a dot, as <see cref="Time"/> counts. The Apple III
    ///  Plus's is a line longer, but for an interlaced picture's second field.
    /// </summary>
    public const long FrameLength = (long)LineLength * FrameLines;

    /// <summary>
    ///  The lines the beam draws, 0-191; the rest of the frame's are vertical blanking.
    /// </summary>
    public const int VisibleLines = 192;

    /// <summary>
    ///  The columns the beam draws; the rest of a line is horizontal blanking.
    /// </summary>
    public const int VisibleColumns = 40;

    /// <summary>
    ///  The columns of a line, each a state of the slot clock: 0-39 visible, 40-64 horizontal blanking.
    /// </summary>
    public const int LineColumns = 65;

    private const string Controller = "Apple III built-in disk controller";

    private static readonly string[] s_memoryAreas = Enum.GetNames<Apple3MemoryArea>();

    private int _lineTime;
    private int _line;
    private bool _drawing;
    private bool _verticalBlank;
    private int _lastFrameLines;
    private bool _irq;
    private bool _nmi;
    private IDevice[]? _devices;
    private int _deviceChanges;

    // Time owed to the SoftCard ///'s Z80, less than a T-state.
    private int _z80Time;

    // Whether the SoftCard /// held the 6502 in the last cycle.
    private bool _held;

    // The cycle under way: its length, its speed, and whether the 6502 stepped in it with an NMI pending, so took it.
    // While it has Z80 T-states left, the card that runs them and the address the 6502 is at.
    private int _cycleUnits;
    private bool _cycleSlow;
    private bool _nmiTaken;
    private SoftCard3? _tStateCard;
    private ushort _heldAddress;

    /// <summary>
    ///  Constructs a machine at power-on.
    /// </summary>
    /// <param name="roms">The firmware.</param>
    /// <param name="ramKilobytes">128, 256 or 512.</param>
    /// <param name="plus">Whether it is an Apple III Plus.</param>
    public Apple3Machine(Apple3Roms roms, int ramKilobytes = 256, bool plus = false)
    {
        IsPlus = plus;
        LinesPerFrame = plus ? PlusFrameLines : FrameLines;
        _lastFrameLines = LinesPerFrame;
        Bus = new(roms, ramKilobytes);
        Video = new(Bus, plus);
        Drives =
        [
            new(Bus.Disk, 1, "disk1", "Built-in drive (.D1)", ".D1", "Built-in 5¼-inch floppy drive", Controller),
            new(Bus.Disk, 2, "disk2", "External drive 1 (.D2)", ".D2", "Disk III 5¼-inch floppy drive", Controller),
            new(Bus.Disk, 3, "disk3", "External drive 2 (.D3)", ".D3", "Disk III 5¼-inch floppy drive", Controller),
            new(Bus.Disk, 4, "disk4", "External drive 3 (.D4)", ".D4", "Disk III 5¼-inch floppy drive", Controller)
        ];

        Processor = new(Bus, ProcessorVariant.Mos6502);

        // Where the beam is at power-on is happenstance; it starts where MAME's does, at the start of vertical
        // blanking, so the two run in step.
        _line = VisibleLines;
        _verticalBlank = true;
        Bus.SetDrawing(drawing: false);
        Bus.SetVerticalBlank(blanking: true);
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the memory and devices.
    /// </summary>
    public Apple3Bus Bus { get; }

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public Apple3Video Video { get; }

    /// <summary>
    ///  Gets whether this is an Apple III Plus.
    /// </summary>
    public bool IsPlus { get; }

    /// <summary>
    ///  Gets the lines of a frame: 262, or the Apple III Plus's 263, of which an interlaced picture's second field
    ///  leaves out the last.
    /// </summary>
    public int LinesPerFrame { get; }

    /// <summary>
    ///  Gets or sets whether the Apple III Plus's interlace switch is on; it is off at first. Switched off, the picture
    ///  goes on as the first field at once.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  The switch is turned on, and the machine is not an Apple III Plus, the one with the switch.
    /// </exception>
    public bool Interlaced
    {
        get => Video.Interlaced;
        set
        {
            if (value && !IsPlus)
            {
                throw new InvalidOperationException("Only the Apple III Plus has an interlace switch.");
            }

            Video.Interlaced = value;
            Video.SecondField &= value;
        }
    }

    /// <summary>
    ///  Gets the CPU, a Synertek 6502A.
    /// </summary>
    public Processor<Apple3Bus> Processor { get; }

    /// <summary>
    ///  Gets the time since power-on, in thousandths of a 14.318 MHz dot.
    /// </summary>
    public long Time { get; private set; }

    /// <summary>
    ///  Gets the slot clock's ticks since power-on, at <see cref="SlotClockHertz"/>: the master clock's time, whatever
    ///  speed the 6502 runs at, so a host paces on it. It goes on across RESET.
    /// </summary>
    public ulong SlotClockTicks => (ulong)(Time / SlotClockTick);

    /// <summary>
    ///  Gets how many cycles at the 6502's slowest rate fit before a number of slot clock ticks from now, counting from
    ///  the master clock's time, so the part of the current tick already gone is not given again.
    /// </summary>
    /// <param name="ticks">The slot clock ticks left, to the tick a deadline falls on.</param>
    /// <param name="maximum">The most cycles wanted.</param>
    /// <returns>The cycles: at least one, as a cycle cannot be split, and at most <paramref name="maximum"/>.</returns>
    public int CyclesBefore(ulong ticks, int maximum)
    {
        maximum = Math.Max(1, maximum);
        if (ticks == 0) { return 1; }

        // So many ticks hold more than the maximum, however much of the current one has gone.
        if (ticks > 2 * (ulong)maximum) { return maximum; }
        ulong left = ticks * SlotClockTick - (ulong)(Time % SlotClockTick);
        return (int)Math.Clamp(left / SlowCycle, 1UL, (ulong)maximum);
    }

    /// <summary>
    ///  Gets the cycles since power-on, which go on while the SoftCard /// holds the 6502.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets the line the beam is on: 0-191 visible, the rest vertical blanking, to 261 or, on the Apple III Plus, 262.
    /// </summary>
    public int Line => _line;

    /// <summary>
    ///  Gets the column of the line the beam is in: 0-39 visible, 40-64 horizontal blanking, whose last is stretched by
    ///  two dots.
    /// </summary>
    public int Column => Math.Min(_lineTime / SlotClockTick, LineColumns - 1);

    /// <summary>
    ///  Gets how long until the beam next reaches the start of a column, in thousandths of a dot, as <see cref="Time"/>
    ///  counts: a whole frame when it is there now. An interlaced picture's second field has no line 262, so the beam
    ///  comes to it every other frame.
    /// </summary>
    /// <param name="line">The line, less than <see cref="LinesPerFrame"/>.</param>
    /// <param name="column">The column, 0-64.</param>
    /// <param name="since">
    ///  How long before now to count from, less than a frame: a start the beam has reached since then is given, as
    ///  zero or less, rather than the next one.
    /// </param>
    /// <returns>The time, zero or less when the beam reached it within <paramref name="since"/> before now.</returns>
    public long TimeToBeam(int line, int column, long since = 0)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(line);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(line, LinesPerFrame);
        ArgumentOutOfRangeException.ThrowIfNegative(column);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(column, LineColumns);
        ArgumentOutOfRangeException.ThrowIfNegative(since);

        // From the frame before the beam's, which a time since may reach into.
        long distance = ((long)(line - _line - _lastFrameLines) * LineLength) + (column * SlotClockTick) - _lineTime;
        if (line < _lastFrameLines && distance > -since) { return distance; }
        distance += (long)_lastFrameLines * LineLength;

        // The field changes as vertical blanking starts, so the lines drawn before it end with the next field's count.
        bool second = _line < VisibleLines ? Interlaced && !Video.SecondField : Video.SecondField;
        while (true)
        {
            int lines = second ? FrameLines : LinesPerFrame;
            if (line < lines && distance > -since) { return distance; }
            distance += (long)lines * LineLength;
            second = Interlaced && !second;
        }
    }

    /// <summary>
    ///  Gets the drives: the built-in one, then the three external ones, as SOS names them .D1-.D4.
    /// </summary>
    public IReadOnlyList<Apple2FloppyDrive> Drives { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The four floppy drives, then the ProFile on each slot's ProFile card, in slot order. The list is made again
    ///   only when a card goes in or comes out.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<IDevice> Devices
    {
        get
        {
            if (_devices is null || _deviceChanges != Bus.CardChanges)
            {
                List<IDevice> devices = [.. Drives];
                for (int slot = 1; slot <= 4; slot++)
                {
                    if (Bus.ProFileIn(slot) is { } card) { devices.Add(card.Drive); }
                }

                _devices = [.. devices];
                _deviceChanges = Bus.CardChanges;
            }

            return _devices;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the SoftCard /// holds the 6502, its last access is marked stalled: the cycle went by without it.
    ///  </para>
    /// </remarks>
    public ProcessorCycle LastCycle => _held ? Processor.LastCycle with { IsStalled = true } : Processor.LastCycle;

    /// <summary>
    ///  Presses RESET, alone or with CONTROL. With the environment register's NMI enable set, RESET alone interrupts
    ///  (NMI) and CONTROL-RESET resets the processor; otherwise the key does nothing. In Apple II emulation both
    ///  interrupt, so CONTROL-RESET runs the emulation's reset code, which the NMI vector points at, and the machine
    ///  stays an Apple II.
    /// </summary>
    /// <param name="control">Whether CONTROL is held.</param>
    public void PressReset(bool control)
    {
        if ((Bus.Environment & Apple3Bus.NmiEnable) == 0) { return; }
        if (control && !Bus.AppleIIMode)
        {
            Reset();
        }
        else
        {
            Processor.Signals |= ProcessorSignals.NonMaskableInterrupt;
            _nmi = true;
            _resetEntry = NmiVector;
        }
    }

    /// <summary>
    ///  Resets the processor and the devices a reset reaches, keeping RAM and the VIAs, as CONTROL-RESET does. A cycle
    ///  <see cref="StepTState"/> stopped in the middle of finishes first, as a reset comes between cycles.
    /// </summary>
    public void Reset()
    {
        while (_tStateCard is { } card) { RunTState(card); }
        Bus.ResetDevices();
        Processor.Reset();
        _resetEntry = ResetVector;
    }

    /// <summary>
    ///  Advances the CPU and the devices by one CPU cycle, or finishes the cycle <see cref="StepTState"/> started.
    /// </summary>
    public void StepCycle()
    {
        if (_tStateCard is null) { StartCycle(); }
        while (_tStateCard is { } card) { RunTState(card); }
    }

    /// <summary>
    ///  Advances by one of the SoftCard ///'s Z80 T-states while it runs, so a debugger can stop at a Z80 instruction
    ///  that starts mid-cycle; otherwise by a whole cycle, as <see cref="StepCycle"/> does.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Z80 keeps its own clock, so a cycle holds as many of its T-states as fit in the cycle's time, carried
    ///   over from one cycle to the next: at 1 MHz two, now and then three, and at 2 MHz one, now and then two. The
    ///   step that starts a cycle runs the 6502's part of it, or holds the 6502, and the cycle's first T-state; each
    ///   step after runs one more, and the cycle's last also runs the devices' part of it.
    ///  </para>
    /// </remarks>
    public void StepTState()
    {
        if (_tStateCard is null)
        {
            StartCycle();
            if (_tStateCard is null) { return; }
        }

        RunTState(_tStateCard);
    }

    /// <summary>
    ///  Gets whether <see cref="StepTState"/> has started a cycle that it has T-states left of.
    /// </summary>
    public bool MidCycle => _tStateCard is not null;

    // Starts a cycle: the 6502's part of it, and the time it gives the SoftCard ///'s Z80. With no T-state owed, the
    // cycle is done.
    private void StartCycle()
    {
        bool irq = Bus.InterruptRequested;
        if (irq != _irq)
        {
            Processor.Signals = irq
                ? Processor.Signals | ProcessorSignals.InterruptRequest
                : Processor.Signals & ~ProcessorSignals.InterruptRequest;

            _irq = irq;
        }

        bool slow = Bus.IsSlow || (_drawing && (Bus.Environment & Apple3Bus.VideoEnable) != 0);
        int units = slow ? SlowCycle : FastCycle;
        _cycleUnits = units;
        _cycleSlow = slow;
        bool stepped = Bus.SoftCard is { } card ? StartWithSoftCard(card, units) : StepProcessor();

        // An NMI raised after the 6502's step, while a debugger stops mid-cycle, waits for its next one.
        _nmiTaken = _nmi && stepped;
        if (_tStateCard is null) { FinishCycle(); }
    }

    // Runs one of the cycle's T-states on the Z80, and finishes the cycle after its last. A Z80 that stops running,
    // waiting at its next access after giving the bus back, has no more T-states in the cycle: the time left over is
    // what the cycle's T-states would have left. A card taken out mid-cycle runs no more.
    private void RunTState(SoftCard3 card)
    {
        if (ReferenceEquals(Bus.SoftCard, card)) { card.StepTState(_heldAddress); }
        _z80Time -= SoftCard3.TState;
        if (_z80Time >= SoftCard3.TState && card.Running && ReferenceEquals(Bus.SoftCard, card)) { return; }
        _z80Time %= SoftCard3.TState;
        _tStateCard = null;
        FinishCycle();
    }

    // The devices' part of the cycle, after the 6502's and the Z80's.
    private void FinishCycle()
    {
        int units = _cycleUnits;
        Bus.TickDisk(_cycleSlow);
        if (_nmiTaken)
        {
            Processor.Signals &= ~ProcessorSignals.NonMaskableInterrupt;
            _nmi = false;
        }

        Time += units;
        Cycles++;
        Bus.Advance(units);
        _lineTime += units;
        if (_lineTime >= LineLength)
        {
            _lineTime -= LineLength;
            _line++;
            if (_line >= (Video.SecondField ? FrameLines : LinesPerFrame))
            {
                _lastFrameLines = _line;
                _line = 0;
                Video.EndVerticalBlank();
            }

            if (_line < VisibleLines) { Video.StartLine(_line); }

            // The field output's pulse, as vertical blanking starts.
            if (_line == VisibleLines) { Video.SecondField = Interlaced && !Video.SecondField; }
        }

        UpdateBeam();
    }

    /// <summary>
    ///  Executes an exact cycle budget.
    /// </summary>
    /// <param name="cycles">The cycle budget.</param>
    public void Run(ulong cycles)
    {
        for (ulong i = 0; i < cycles; i++) { StepCycle(); }
    }

    /// <summary>
    ///  Completes an instruction within an explicit cycle budget.
    /// </summary>
    /// <param name="maximumCycles">The maximum number of cycles.</param>
    /// <returns>The execution result.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 32)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        // The machine's cycles, which go on while a SoftCard holds the 6502.
        ulong cycles = 0;
        bool instruction = Processor.CurrentOpCode is not null;
        for (int i = 0; i < maximumCycles; i++)
        {
            StepCycle();
            cycles++;
            instruction |= Processor.FetchedOpcode;
            if (Processor.Status != ProcessorExecutionStatus.Running)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = cycles
                };
            }

            if (instruction && Processor.IsInstructionBoundary)
            {
                return new() { Stop = StepStop.InstructionRetired, Cycles = cycles };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = cycles };
    }

    /// <summary>
    ///  Reads the text screen, in the system bank: 40 columns, or 80 when the switches choose 80-column text.
    /// </summary>
    /// <returns>
    ///  24 lines, with inverse and flashing characters shown as normal ones and codes below <c>$20</c> as the capitals
    ///  they stand for. Graphics modes read as the 40-column page. In Apple II emulation the codes are the Apple II's,
    ///  whose inverse and flashing characters are <c>$00-$7F</c>. An interlaced picture reads as its second field,
    ///  which shows the page the program chose.
    /// </returns>
    public string[] ReadTextScreen()
    {
        bool appleII = Bus.AppleIIMode;
        byte switches = Bus.VideoSwitches;
        bool eighty = !appleII && (switches & 0x0A) == 0x02;
        bool page2 = (switches & 0x04) != 0;
        int system = Bus.Ram.Length - 0x8000;
        int primary = system + (page2 ? 0x800 : 0x400);
        int secondary = system + (page2 ? 0x400 : 0x800);
        string[] lines = new string[24];
        Span<char> line = stackalloc char[80];
        for (int row = 0; row < 24; row++)
        {
            int start = ((row & 7) << 7) + ((row >> 3) * 40);
            for (int column = 0; column < 40; column++)
            {
                if (eighty)
                {
                    line[column * 2] = Character(Bus.Ram[primary + start + column]);
                    line[(column * 2) + 1] = Character(Bus.Ram[secondary + start + column]);
                }
                else
                {
                    line[column] = Character(Bus.Ram[primary + start + column]);
                }
            }

            lines[row] = new string(line[..(eighty ? 80 : 40)]);
        }

        return lines;

        char Character(byte value)
        {
            int code = value & (appleII && value < 0x80 ? 0x3F : 0x7F);
            return (char)(code < 0x20 ? code + 0x40 : code);
        }
    }

    /// <inheritdoc/>
    string IMachine.Id => "apple3";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Apple3MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.QueueKey(code);

    private bool StepProcessor()
    {
        Processor.StepCycle();
        _held = false;
        return true;
    }

    // The SoftCard ///'s Z80 has the bus, or is finishing its last instruction after giving it back. The card holds
    // the 6502 at its next read, which is its next opcode fetch; until the 6502 gets there, the Z80 waits. After the
    // Z80 gives the bus back, both run until the Z80's next access, which WAIT holds. The Z80 keeps its own clock,
    // so the cycle owes it the T-states that fit in the cycle's time. Returns whether the 6502 stepped.
    private bool StartWithSoftCard(SoftCard3 card, int units)
    {
        card.Advance(units);
        bool held = card.OwnsBus && Processor.IsInstructionBoundary;
        if (!held) { Processor.StepCycle(); }
        _held = held;
        if (!card.Running || (card.OwnsBus && !held))
        {
            _z80Time = 0;
            return !held;
        }

        _heldAddress = Processor.Registers.ProgramCounter;
        _z80Time += units;
        if (_z80Time >= SoftCard3.TState) { _tStateCard = card; }
        return !held;
    }

    private void UpdateBeam()
    {
        bool drawing = _line < VisibleLines && _lineTime < VisibleLength;
        if (drawing != _drawing)
        {
            _drawing = drawing;
            Bus.SetDrawing(drawing);
        }

        bool blank = _line >= VisibleLines;
        if (blank != _verticalBlank)
        {
            _verticalBlank = blank;
            Bus.SetVerticalBlank(blank);
        }
    }

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => SlotClockTicks;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => new(11_250_000, 11);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ReferenceHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => CyclesBefore(ticks, maximum);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   In Apple II emulation CONTROL-RESET is an NMI, the alternate reset, which the environment's NMI enable must
    ///   let through, and the processor cannot be reset: there is no warm reset.
    ///  </para>
    /// </remarks>
    ResetKind IMachineLifecycle.Supported => !Bus.AppleIIMode
        ? ResetKind.Warm
        : (Bus.Environment & Apple3Bus.NmiEnable) != 0 ? ResetKind.Alternate : ResetKind.None;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(((IMachineLifecycle)this).Supported, kind);
        if (kind == ResetKind.Alternate)
        {
            // In Apple II emulation CONTROL-RESET is an NMI, and the processor is not reset.
            PressReset(control: true);
        }
        else
        {
            Reset();
        }
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, Bus.Peek(_resetEntry) | (Bus.Peek((ushort)(_resetEntry + 1)) << 8));

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Typed(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Bus.KeysWaiting;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.ReadArea((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Apple3MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.ReadArea((ushort)address)) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Ram[Bus.RamOffset((ushort)address)] = value;
    }

    // The 6502's rate in its 1.4 MHz mode, for budgets and typing; time is the slot clock's.
    private const int ReferenceHertz = 1_400_000;

    private const ushort ResetVector = 0xFFFC;
    private const ushort NmiVector = 0xFFFA;

    // Where the handler of the last reset starts: the reset vector, or the NMI's for RESET as an interrupt.
    private ushort _resetEntry = ResetVector;

    // Types a key, which the keyboard holds until the program takes it.
    private bool Typed(int code)
    {
        Bus.QueueKey((byte)code);
        return true;
    }

    private static MemoryKind Kind(Apple3MemoryArea area) => area switch
    {
        Apple3MemoryArea.Rom => MemoryKind.Rom,
        Apple3MemoryArea.Io or Apple3MemoryArea.Vias => MemoryKind.Io,
        Apple3MemoryArea.None => MemoryKind.None,
        _ => MemoryKind.Ram
    };
}
