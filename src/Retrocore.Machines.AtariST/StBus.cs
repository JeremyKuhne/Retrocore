// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's board: what is on the 68000's bus, the bus errors, the interrupts, and the waits.
/// </summary>
/// <remarks>
///  <para>
///   Main memory has the first 4 MB, but its first 8 bytes read as the ROM's, which holds the reset vectors; the
///   cartridge port is at <c>$FA0000</c>, the ROM at <c>$FC0000</c> and the chips' registers from <c>$FF8000</c> [1,
///   sections 8 and 9]. The first 520STs' boot ROM is two chips of 8 KB [2], which repeat through the 64 KB their
///   select line has.
///  </para>
///  <para>
///   The GLUE ends a cycle in a bus error [1, section 8] [2, "Illegal condition detection"] when a program in user mode
///   uses memory's first 2 KB or the registers, when one writes to the ROM, the cartridge or the first 8 bytes, when it
///   moves a byte to or from the disk DMA's word registers, and when nothing answers in 64 clocks. The first three are
///   taken to come at once. An address inside a chip's block that has no register answers, and reads as 1s.
///  </para>
///  <para>
///   Memory works in slots of four clocks, whose one half is the video's and whose other the 68000's [1, section 2.2],
///   so a cycle to memory or the Shifter starts on the next slot; one to the ROM needn't, as the GLUE answers for it.
///   The 6850s answer with VPA, and the 68000 ends those cycles in time with its E clock, a tenth of its own [3]: with
///   the first of E's falls at least ten clocks after the cycle starts. The documents don't give where E's falls are
///   from power-up, for which one is taken at clock 0, nor the waits of the 68901 and the sound chip, which are taken
///   as one slot.
///  </para>
///  <para>
///   The Mega ST's blitter is another master of the bus [4]. Setting its BUSY bit gives it the bus after one more
///   cycle of the 68000's, in the model's reading of the manual's example, whose <c>NOP</c> still runs. It then has 64
///   bus cycles and the 68000 the time of 64, in turn, or with HOG it has them all, and the 68000's internal work goes
///   on meanwhile. The disk DMA comes before either. What the exchange itself takes isn't given, and is none here. Nor
///   is what the chip does with a bus error: here it reads 1s, and what it writes is lost. The 6850s and the clock,
///   which answer to the 68000's own E clock and VMA, are taken not to answer it, and its own registers don't.
///  </para>
///  <para>
///   The Mega ST's clock is an RP5C15, whose 16 registers are the low four bits of the odd bytes from <c>$FFFC21</c>,
///   with pull-ups for the four above. A PAL that sees VMA selects it [4], so its cycles are the 6850s'.
///  </para>
///  <para>
///   The STacy is an ST with the clock, whose PAL is as the Mega ST's, and an LCD panel (<see cref="StLcdController"/>).
///   A switch in its monitor port holds the 68901's monitor line low, as a monochrome monitor does, until a plug opens
///   it [8]: a color monitor here is one on that port, and the panel is then taken to be out of use.
///  </para>
///  <para>
///   The STE has its ROM at <c>$E00000</c>, sampled sound (<see cref="StSampledSound"/>) with a volume control on a
///   serial line (<see cref="StMicrowire"/>), and two controller ports (<see cref="StControllerPorts"/>). While sound
///   plays, the monochrome monitor's line is inverted at the 68901, and its timer A has the sound for its input [6].
///   Its PAL board clock is 8.021247 MHz, independent of the 8.010613 MHz sound clock [6]. The 8.054 MHz NTSC board is not modeled.
///   No bus error comes after the sound's last register: Oxygene's STNICCC 2000 writes <c>$FF8926</c> and takes a bus
///   error for a machine without the sound. That it holds to <c>$FF893F</c>, for a block of 64 bytes, is an assumption.
///  </para>
///  <para>
///   The interrupts are the GLUE's two, levels 2 and 4, which have the 68000's autovectors, and the 68901's, level 6,
///   which gives a vector of its own [1, section 10]. The 68901's lines are, from bit 7: the monochrome monitor's
///   detect, low with one; RI; the floppy controller's interrupt, low; the two 6850s', low; the blitter's, high while
///   it is busy [5] and on a model without one; CTS; DCD; and the printer's BUSY. Its timer B counts the display's
///   lines [1, section 5.2]. The last three are the ports' (<see cref="StPorts"/>).
///  </para>
///  <para>
///   The Mega STE's interrupts go through its system control unit (<see cref="MegaSteControlUnit"/>), and its 68000
///   can run at 16 MHz (<see cref="MegaSteAccelerator"/>). Where the STE has controller ports it has eight switches,
///   which read in the high byte of <c>$FF9200</c>: bit 7 is taken as 1 for sampled sound and bit 6 as 0 for a
///   high-density drive, as TOS 2.06 has them. Bits 0 and 1 of <c>$FF860E</c> give the floppy controller 16 MHz and
///   tell the drive [7]; TOS writes both alike, and here both make the density high. The Z85C30 at <c>$FF8C80</c> has
///   the 68000's 8 MHz for its PCLK, 3.672 MHz for channel A and the 68901's crystal for channel B; address line 2
///   chooses the channel and line 1 its data. Its interrupt is level 5, and gives its own vector [7]. Its waits are
///   taken as the 68901's. Nothing is in the VME slot or the coprocessor's socket, and nothing on the network port.
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>520ST and 1040ST Service Manual</em> (Atari), with schematic C070112 (1985); [3] <em>M68000
///   Microprocessors User's Manual</em>, revision 8 (Motorola, 1993), appendix B; [4] schematic C100166 of the Mega ST
///   (Atari, 19 February 1987); [5] <em>User Manual for the Atari ST Bit-Block Transfer Processor (BLiTTER)</em>
///   (Atari, 17 June 1987), section 4.6; [6] schematic C300780-001 of the STE (Atari, 3 October 1989), sheets 1 to 5,
///   and <em>STE Developer Addendum</em> (Atari, 25 May 1989); [7] the Mega STE's schematic, revision 2 (Atari, 25
///   April 1990), sheets 4, 7, 8 and 10; [8] the STacy's schematic C103419 (Atari, 19 January 1989), sheets 1 to 4.
///  </para>
/// </remarks>
public sealed class StBus : ISignaledBus<uint, ushort, M68000BusAccess>
{
    private const uint AddressMask = 0xFF_FFFF;
    private const uint CartridgeStart = 0xFA_0000;
    private const uint EndOfCartridge = 0xFC_0000;
    private const uint Registers = 0xFF_8000;
    private const int BlitterMask = 0x3E;
    private const int SyncModeOffset = 0x20A;
    private const int ResolutionOffset = 0x260;
    private const uint SystemMemory = 0x800;
    private const uint ResetVectors = 8;
    private const int MicrowireData = 0x922;
    private const int MicrowireMask = 0x924;
    private const int SampledSoundOffset = 0x900;
    private const int ControllersOffset = 0x1200;
    private const int DirectionsOffset = 0x1202;
    private const int DensityOffset = 0x60E;
    private const ushort Switches = 0xBFFF;
    private const ulong SerialClockA = 3_672_000;
    private const uint RomMask = 0x3_FFFE;
    private const int RomSelectSize = 0x1_0000;

    // The blitter's turn, in bus cycles, and the 68000's, in the clocks they take.
    private const int BlitterCycles = 64;
    private const int ProcessorTurn = BlitterCycles * StGlue.SlotClocks;

    /// <summary>
    ///  The most hard disks on the hard disk port (<em>Application Notes on the Atari Computer System Interface</em>,
    ///  Atari, 1985, section 1).
    /// </summary>
    public const int MostHardDisks = 8;

    private const int ShortestCycle = 4;
    private const int ClocksPerECycle = 10;
    private const int ChipWait = StGlue.SlotClocks;
    private const int Unanswered = 64;
    private const int DmaBurstClocks = StDma.BurstSize / 2 * StGlue.SlotClocks;

    // The hard disk port moves up to 8 megabits a second (Application Notes on the ACSI, section 1).
    private const int ClocksPerPortByte = 8;
    private const ushort Undriven = 0xFFFF;

    // The drives have 80 cylinders, and step to a few more, which programs format.
    private const int LastCylinder = 85;

    // The rates of the 68901's timers and of the 6850s.
    private const ulong TimerClock = 2_457_600;
    // See docs/AtariSTTiming.md. Mostek's delay-mode start-to-interrupt error permits about 4–14 board
    // clocks, not a measured count-to-IRQ delay. Event counts, pulse width and other sources are separate.
    // The delay-only sweep with PAL clocks found 8–14 working for MPPView with either 8- or 16-clock
    // acknowledge. Eight has no margin; recheck it if acknowledge timing or interrupt admission moves.
    private const ulong DelayRequestClocks = 8;
    private readonly Action<int, long> _delayRequest;
    private readonly ulong[] _delayRequests = new ulong[16];
    private ulong _nextDelayRequest = ulong.MaxValue;
    private ulong _delayRequestAt = ulong.MaxValue;
    private ulong _delayRequestClock;
    private readonly ulong _boardClocksPerSecond;

    // Inferred compatibility value, in 8 MHz board clocks even at 16 MHz CPU speed. Troed's ST STE
    // Scanlines (MMU, ST) illustrates four clocks from comparison to DE (376 to 380) on one ST.
    // The MK68901's four timer periods are a minimum stable input time used here as a stand-in for
    // unspecified count latency. The fourth-sample hypothesis gives about 13.8–17.0 clocks with phase.
    // Cuddly Demos clears 381 menu frames at 17–24, not 16, so 17 has no margin. Our Hatari 2.6.1 read
    // probes fit 19–20 better. No hardware latency is known; see docs/AtariSTTiming.md.
    private const ulong TimerBDisplayDelay = 17;

    private const int ClocksPerAciaClock = 16;
    private const int MidiClocksPerCharacter = 160;

    // The 68901's lines, all high but those pulled low.
    private const byte BlitterLine = 0x08;
    private const byte AciaLine = 0x10;
    private const byte DiskLine = 0x20;

    // CTS and DCD, held low by the device on the serial port, and the printer's BUSY.
    private const byte SerialLines = 0x06;
    private const byte PrinterBusy = 0x01;
    private const byte MonochromeLine = 0x80;

    // The sound chip's port A.
    private const byte SideZero = 0x01;
    private const byte DriveAOff = 0x02;
    private const byte DriveBOff = 0x04;

    private readonly List<ScsiHardDiskSlot> _hardDisks = [];
    private readonly byte[] _rom;
    private readonly uint _romStart;
    private readonly uint _romEnd;
    private readonly bool _isMonochrome;
    private ulong _clock;
    private ulong _timerClock;
    private ulong _timerBEdge = ulong.MaxValue;
    private ulong _crystalClock;
    private ulong _floppyClock;
    private ulong _keyboardClock;

    // The first clock that must run every chip. Zero means the next slice; chips can still be behind.
    private ulong _due;
    private int _level;
    private ulong _timerRemainder;
    private ulong _keyboardRemainder;
    private ulong _soundClock;
    private ulong _soundBoardClock;
    private ulong _soundRemainder;
    private ulong _nextSoundWord;
    private int _soundWordWaits;
    private ulong _portClock;
    private bool _portsAwake;
    private int _portWake;
    private bool _aciaInterrupt;
    private bool _floppyInterrupt;
    private ulong _nextAciaClock = ClocksPerAciaClock;
    private ulong _changeClock;
    private ulong _videoStart;
    private ulong _videoEnd;
    private ulong _previousVideoStart;
    private ulong _previousVideoEnd;
    private uint _videoLineSkip;
    private ulong _crystalRemainder;

    // Where the blitter next takes the bus, the cycles left of its turn, and where the 68000's last cycle ends.
    private ulong _blitterClock;
    private int _blitterTurn;
    private bool _blitterTakingBus;
    private bool _soundPlays;
    private byte _density;
    private ulong _processorClock;

    /// <summary>
    ///  Creates the board at power-up, its memory 0.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">
    ///  Its ROM, high byte first, copied: TOS, of the model's <see cref="StModel.TosSize"/>, or the 16 KB boot ROM,
    ///  which the STE doesn't take.
    /// </param>
    /// <param name="keyboardRom">The keyboard's firmware, 4 KB, copied.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="ramSize">The size of main memory, in bytes, or null for the model's own.</param>
    /// <exception cref="ArgumentException">A ROM is not its size.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The model doesn't take <paramref name="ramSize"/>.</exception>
    public StBus(
        StModel model,
        ReadOnlySpan<byte> rom,
        ReadOnlySpan<byte> keyboardRom,
        StMonitor monitor = StMonitor.Color,
        int? ramSize = null)
    {
        ArgumentNullException.ThrowIfNull(model);
        if (rom.Length != model.TosSize && (model.IsEnhanced || rom.Length != StModel.BootRomSize))
        {
            string size = model.IsEnhanced ? "256K" : "192K, or 16K for the boot ROM";
            throw new ArgumentException($"The {model.Name}'s ROM is {size}.", nameof(rom));
        }

        int memory = ramSize ?? model.RamSize;
        if (!model.RamSizes.Contains(memory))
        {
            string sizes = string.Join(", ", model.RamSizes.Select(size => $"{size / 1024}K"));
            throw new ArgumentOutOfRangeException(nameof(ramSize), memory, $"The {model.Name}'s memory is {sizes}.");
        }

        _boardClocksPerSecond = model.BoardClocksPerSecond;
        _delayRequest = DelayTimerRequest;
        _rom = rom.ToArray();
        _romStart = model.TosAddress;
        _romEnd = _romStart + (uint)model.TosSize;
        _isMonochrome = monitor == StMonitor.Monochrome;
        Glue = new() { IsEnhanced = model.IsEnhanced };
        MemoryController = new(memory, model.IsEnhanced);
        Lcd = model.HasLcd && _isMonochrome ? new() : null;
        Shifter = new(MemoryController, Glue, monitor, model.IsEnhanced, Lcd);
        FloppyController = new((int)_boardClocksPerSecond, wd1772: true)
        {
            LastCylinder = LastCylinder,
            SensesRemoval = true
        };

        Dma = new(MemoryController, FloppyController);
        if (model.IsEnhanced)
        {
            SampledSound = new(MemoryController);
            Microwire = new();
            Controllers = model.IsAccelerated ? null : new();
        }

        if (model.IsAccelerated)
        {
            ControlUnit = new();
            Accelerator = new();
            SerialController = new(_boardClocksPerSecond, _boardClocksPerSecond, SerialClockA, TimerClock);
            Modem2 = new(
                SerialController, channelB: true, "modem2", "Modem 2", "RS-232 serial port",
                () => SerialReadyChanged(channelB: true));

            Serial2 = new(
                SerialController, channelB: false, "serial2", "Serial 2", "RS-232 serial port",
                () => SerialReadyChanged(channelB: false));

            Modem2.Sender.Wake = Serial2.Sender.Wake = RequestPortWake;
            SerialController.Transmitted = (channelB, value) => (channelB ? Modem2 : Serial2).Send(value);
        }

        Audio = new(SoundChip, SampledSound, Microwire?.Volume);
        Keyboard = new(keyboardRom, KeyboardAcia);
        Ports = new(Mfp, MidiAcia, _boardClocksPerSecond);
        Ports.SerialSender.Wake = RequestPortWake;
        Ports.MidiSender.Wake = RequestPortWake;
        Ports.PrinterPort.Wake = RequestPortWake;
        Blitter = model.HasBlitter ? new(this) : null;
        Clock = model.HasClock ? new() : null;

        SetHardDiskCount(1);

        // The board ties the controller's DDEN low.
        FloppyController.SetDensity(doubleDensity: true);
        MidiAcia.CyclesPerCharacter = MidiClocksPerCharacter;
        Reset();
    }

    /// <summary>
    ///  Gets the ROM, high byte first.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the memory controller, with main memory.
    /// </summary>
    public StMemoryController MemoryController { get; }

    /// <summary>
    ///  Gets the video's timing and its interrupts.
    /// </summary>
    public StGlue Glue { get; }

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public StShifter Shifter { get; }

    /// <summary>
    ///  Gets the STacy's LCD controller, or null for a model without one or with another monitor on its port.
    /// </summary>
    public StLcdController? Lcd { get; }

    /// <summary>
    ///  Gets the 68901.
    /// </summary>
    public Mk68901 Mfp { get; } = new();

    /// <summary>
    ///  Gets the keyboard's 6850.
    /// </summary>
    public Acia6850 KeyboardAcia { get; } = new();

    /// <summary>
    ///  Gets the MIDI ports' 6850.
    /// </summary>
    public Acia6850 MidiAcia { get; } = new();

    /// <summary>
    ///  Gets the keyboard, with the mouse and the joysticks.
    /// </summary>
    public StKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the sound chip, whose port A selects the floppy drive and its side.
    /// </summary>
    public Ay38910 SoundChip { get; } = new(Ay38910Model.Ym2149);

    /// <summary>
    ///  Gets the printer, serial and MIDI ports.
    /// </summary>
    public StPorts Ports { get; }

    /// <summary>
    ///  Gets the sound output.
    /// </summary>
    public StAudio Audio { get; }

    /// <summary>
    ///  Gets the floppy disk controller.
    /// </summary>
    public WesternDigitalFloppyDiskController FloppyController { get; }

    /// <summary>
    ///  Gets the disk DMA chip.
    /// </summary>
    public StDma Dma { get; }

    /// <summary>
    ///  Gets the bit-block transfer processor, or null for a model without one.
    /// </summary>
    public StBlitter? Blitter { get; }

    /// <summary>
    ///  Gets the clock, or null for a model without one.
    /// </summary>
    public Rp5c15? Clock { get; }

    /// <summary>
    ///  Gets the STE's sampled sound, or null for a model without it.
    /// </summary>
    public StSampledSound? SampledSound { get; }

    /// <summary>
    ///  Gets the STE's port to its volume control, or null for a model without it.
    /// </summary>
    public StMicrowire? Microwire { get; }

    /// <summary>
    ///  Gets the STE's controller ports, or null for a model without them.
    /// </summary>
    public StControllerPorts? Controllers { get; }

    /// <summary>
    ///  Gets the Mega STE's system control unit, or null for a model without it.
    /// </summary>
    public MegaSteControlUnit? ControlUnit { get; }

    /// <summary>
    ///  Gets the Mega STE's clock switch and cache, or null for a model without them.
    /// </summary>
    public MegaSteAccelerator? Accelerator { get; }

    /// <summary>
    ///  Gets the Mega STE's serial controller, or null for a model without it.
    /// </summary>
    public Scc8530? SerialController { get; }

    /// <summary>
    ///  Gets the Mega STE's port Modem 2, on the serial controller's channel B, or null for a model without it.
    /// </summary>
    public SccSerialPort? Modem2 { get; }

    /// <summary>
    ///  Gets the Mega STE's port Serial 2, on the serial controller's channel A, or null for a model without it.
    /// </summary>
    public SccSerialPort? Serial2 { get; }

    /// <summary>
    ///  Gets the interrupt level the board requests: 6 for the 68901, 4 for vertical and 2 for horizontal blanking, or
    ///  what the Mega STE's control unit makes of them.
    /// </summary>
    public int InterruptLevel => ControlUnit is { } unit ? unit.Level
        : Mfp.InterruptRequest ? 6 : Glue.VerticalInterrupt ? 4 : Glue.HorizontalInterrupt ? 2 : 0;

    /// <summary>
    ///  Gets the clock associated with the current interrupt level. Blanking and a matured delay-mode request
    ///  can have a timestamp earlier than the current slice.
    /// </summary>
    internal ulong InterruptClock
    {
        get
        {
            int level = InterruptLevel;
            if (level is not (0 or 2 or 4))
            {
                return level == 6 && _delayRequestAt == _clock ? _delayRequestClock : _clock;
            }

            CatchUpVideo();
            return level == 4 && Glue.VerticalInterrupt ? Glue.VerticalInterruptClock : _changeClock;
        }
    }

    /// <summary>
    ///  Gets the interrupt level as of the last slice that ran every chip, or the last access that could change it.
    /// </summary>
    internal int LevelNow => _level;

    /// <summary>
    ///  Gets the clock the disk DMA or the blitter keeps the bus until.
    /// </summary>
    internal ulong BusHeldUntil { get; private set; }

    /// <summary>
    ///  Gets the program counter the ROM's reset vector gives.
    /// </summary>
    public uint ResetProgramCounter => BinaryPrimitives.ReadUInt32BigEndian(_rom.AsSpan(4));

    /// <summary>
    ///  Gets the last bus cycle's operation since <see cref="ClearLastAccess"/>: a read, a write, an interrupt
    ///  acknowledge, or none.
    /// </summary>
    public BusOperation LastOperation { get; private set; }

    /// <summary>
    ///  Gets the last bus cycle's address, as the 68000 drove it.
    /// </summary>
    public uint LastAddress { get; private set; }

    /// <summary>
    ///  Gets the last bus cycle's data strobes: which bytes of the word at <see cref="LastAddress"/> it moved.
    /// </summary>
    public M68000DataStrobes LastStrobes { get; private set; }

    /// <summary>
    ///  Gets the word the last bus cycle read or wrote.
    /// </summary>
    public ushort LastValue { get; private set; }

    /// <summary>
    ///  Gets whether the last bus cycle read program space.
    /// </summary>
    public bool LastWasProgram { get; private set; }

    /// <summary>
    ///  Forgets the last bus cycle, so <see cref="LastOperation"/> tells whether the next step had one.
    /// </summary>
    internal void ClearLastAccess()
    {
        LastOperation = BusOperation.None;
        LastStrobes = M68000DataStrobes.None;
    }

    /// <summary>
    ///  Gets the cartridge port, whose cartridge TOS looks for as it starts.
    /// </summary>
    public CartridgeSlot<StCartridge> CartridgePort { get; } = new(
        CartridgeSlotIds.Cartridge,
        new DeviceInfo
        {
            Name = "Cartridge",
            Description = "Cartridge port, 128 KB of ROM at $FA0000.",
            Controller = "Cartridge port",
            Formats = ["bin", "img", "rom"]
        },
        CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject | CartridgeSlotCapabilities.ResetRequired);

    /// <summary>
    ///  Gets the places for hard disks on the hard disk port, by their controllers' numbers from 0 (see
    ///  <see cref="SetHardDiskCount"/>).
    /// </summary>
    public IReadOnlyList<ScsiHardDiskSlot> HardDisks => _hardDisks;

    /// <summary>
    ///  Gets the device id of a place for a hard disk.
    /// </summary>
    /// <param name="number">The controller's number.</param>
    /// <returns>The device id, such as <c>acsi0</c>.</returns>
    public static string HardDiskId(int number) => $"acsi{number}";

    /// <summary>
    ///  Sets how many places for hard disks the port has: one at first.
    /// </summary>
    /// <param name="count">From 0 to 8.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="count"/> is another number.</exception>
    public void SetHardDiskCount(int count)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(count);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, MostHardDisks);
        if (count != _hardDisks.Count) { WakePorts(); }
        while (_hardDisks.Count > count)
        {
            _hardDisks.RemoveAt(_hardDisks.Count - 1);
            Dma.Adapters.RemoveAt(_hardDisks.Count);
        }

        while (_hardDisks.Count < count)
        {
            int number = _hardDisks.Count;
            ScsiHardDiskSlot disk = new(
                scsiId: 0,
                HardDiskId(number),
                $"Hard disk {number}",
                $"Hard disk with controller number {number}",
                "Hard disk port",
                "For Atari's HDX to partition, as the size of the SH204",
                _boardClocksPerSecond,
                () => _clock);

            _hardDisks.Add(disk);
            Dma.Adapters.Add(new(number, disk.Drive));
        }
    }

    /// <summary>
    ///  Resets what the reset switch does and the <c>RESET</c> instruction doesn't: the Mega STE's control unit.
    /// </summary>
    internal void PressReset() => ControlUnit?.Reset();

    /// <summary>
    ///  Resets what the reset line reaches, as the reset switch and the <c>RESET</c> instruction do: every chip but the
    ///  6850s and the clock, which have no reset pin, and the STE's LMC1992, which is taken to have none. Nor does it
    ///  reach the Mega STE's control unit, which <see cref="PressReset"/> resets. Memory and its configuration stay
    ///  (<see cref="StMemoryController"/>).
    /// </summary>
    public void Reset()
    {
        Settle();
        _due = 0;
        WakePorts();
        MemoryController.Reset();
        RebaseVideoCounter();
        Glue.Reset();
        Shifter.Reset();
        Lcd?.Reset();
        Mfp.Reset();
        Array.Clear(_delayRequests);
        _nextDelayRequest = _delayRequestAt = ulong.MaxValue;
        SoundChip.Reset();
        _nextSoundWord = ulong.MaxValue;
        FloppyController.Reset();
        Dma.Reset();
        Blitter?.Reset();
        SampledSound?.Reset();
        Microwire?.Reset();
        Controllers?.Reset();
        SerialController?.Reset();
        if (Accelerator is { } accelerator) { accelerator.Control = 0; }
        SetDensity(0);
        SoundPlays(isActive: false, timerInput: false);
        Keyboard.Reset();
        PortAChanged();
        InputsChanged();
    }

    /// <summary>
    ///  Gets the clock the chips have run to.
    /// </summary>
    internal ulong DeviceClock => _clock;

    /// <summary>
    ///  Gets the exclusive end of the quiet clocks, or zero when a host port has woken.
    /// </summary>
    internal ulong QuietUntil => Volatile.Read(ref _portWake) == 0 ? _due : 0;

    /// <summary>
    ///  Advances to the start of the final idle step of an already checked quiet run.
    /// </summary>
    /// <param name="clock">The board clock at that step.</param>
    internal void PassIdle(ulong clock) => _clock = clock;

    /// <summary>
    ///  Runs the video, the 68901, the disks, the sound chip, the serial lines and the keyboard to a clock.
    /// </summary>
    /// <param name="clock">The board's clocks since power-up.</param>
    public void RunTo(ulong clock)
    {
        Settle();
        _due = 0;
        AcceptPortWake();
        RunSlice(clock);
    }

    /// <summary>
    ///  Passes one board slice, running the chips only at a possible change seen by the processor.
    /// </summary>
    /// <param name="clock">The board's clocks since power-up.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal void PassTo(ulong clock)
    {
        if (clock < _due && Volatile.Read(ref _portWake) == 0) { _clock = clock; }
        else { RunEvent(clock); }
    }

    /// <summary>
    ///  Passes one Mega STE slice only if the board and SCC have no event at that clock.
    /// </summary>
    /// <param name="clock">The board's clocks since power-up.</param>
    internal void PassMegaSteTo(ulong clock)
    {
        if (clock < QuietUntil && SerialController is { } serial && serial.TryAdvanceWithoutEvent(clock))
        {
            _clock = clock;
        }
        else
        {
            RunEvent(clock);
        }
    }

    private void RunEvent(ulong clock)
    {
        // The event's whole slice runs in the original order, notably the video edge before the MFP ticks.
        RunTo(clock);
        _level = InterruptLevel;
        _due = NextEvent();
    }

    /// <summary>
    ///  Brings the chips up to the last slice before the board is observed outside the CPU's batch.
    /// </summary>
    internal void Settle()
    {
        CatchUpVideo();
        SettleTimers(portsAwake: false);
        SettleClock();
        SettleFloppy();
        SettleSound();
        SettleKeyboard(portsAwake: false);
    }

    /// <summary>
    ///  Brings the board up to date and leaves it ready to check all deadlines on the next batch.
    /// </summary>
    internal void EndBatch()
    {
        Settle();
        _due = 0;
    }

    private ulong NextEvent()
    {
        if (_portsAwake
            || SampledSound is { IsIdle: false }
            || Microwire is { IsSending: true }
            || !MidiAcia.IsTransmitterIdle)
        {
            return 0;
        }

        ulong due = Glue.NextInterrupt(Mfp.CountsDisplay || MemoryController.LineOffset != 0);
        due = Math.Min(due, _nextDelayRequest);
        if (_timerBEdge < due && Mfp.TimerBEdgeMatters) { due = _timerBEdge; }
        if (Blitter is { IsBusy: true })
        {
            // A processor cycle may put off the next turn, but cannot move it earlier.
            ulong turn = BlitterSlot;
            due = Math.Min(due, turn);
        }

        int receive = KeyboardAcia.ClocksUntilReceiveCompletion();
        if (receive == 0) { return 0; }
        if (receive != int.MaxValue)
        {
            due = Math.Min(due, _nextAciaClock + ((ulong)(receive - 1) * ClocksPerAciaClock));
        }

        long quiet = FloppyController.QuietTicks;
        if (quiet != long.MaxValue) { due = Math.Min(due, _clock + (ulong)quiet + 1); }

        long timer = Mfp.ClocksToNextEvent;
        if (timer != long.MaxValue)
        {
            ulong clocks = ((ulong)timer * _boardClocksPerSecond) - _timerRemainder;
            due = Math.Min(due, _clock + ((clocks + TimerClock - 1) / TimerClock));
        }

        return due;
    }

    private void SettleTimers(bool portsAwake = false)
    {
        ulong elapsed = _clock - _timerClock;
        _timerRemainder += elapsed * TimerClock;
        if (_timerRemainder >= _boardClocksPerSecond)
        {
            int clocks = (int)(_timerRemainder / _boardClocksPerSecond);
            Mfp.AdvanceWithDelayRequests(clocks, _delayRequest);
            if (portsAwake) { Ports.SerialSender.Advance(clocks); }
            _timerRemainder -= (ulong)clocks * _boardClocksPerSecond;
        }

        _timerClock = _clock;
        if (_nextDelayRequest <= _clock) { ReleaseTimerRequests(); }
    }

    private void DelayTimerRequest(int channel, long ticks)
    {
        ulong sinceClock = _timerRemainder - ((_clock - _timerClock) * TimerClock);
        ulong clocks = (((ulong)ticks * _boardClocksPerSecond) - sinceClock + TimerClock - 1) / TimerClock;
        ulong due = _timerClock + clocks + DelayRequestClocks;
        _delayRequests[channel] = due;
        _nextDelayRequest = Math.Min(_nextDelayRequest, due);
    }

    private void ReleaseTimerRequests()
    {
        ulong next = ulong.MaxValue;
        ulong raised = ulong.MaxValue;
        for (int channel = 0; channel < _delayRequests.Length; channel++)
        {
            ulong due = _delayRequests[channel];
            if (due == 0) { continue; }
            if (due > _clock)
            {
                next = Math.Min(next, due);
                continue;
            }

            bool wasRequesting = Mfp.InterruptRequest;
            Mfp.ReleaseDelayRequest(channel);
            if (!wasRequesting && Mfp.InterruptRequest) { raised = Math.Min(raised, due); }
            _delayRequests[channel] = 0;
        }

        _nextDelayRequest = next;
        if (raised == ulong.MaxValue) { return; }
        _delayRequestAt = _clock;
        _delayRequestClock = raised;
    }

    private void SettleClock()
    {
        if (Clock is null) { return; }
        RunClock(_clock - _crystalClock);
        _crystalClock = _clock;
    }

    private void SettleFloppy()
    {
        if (_floppyClock == _clock) { return; }
        FloppyController.Advance((long)(_clock - _floppyClock));
        _floppyClock = _clock;
    }

    private void SettleSound()
    {
        ulong sound = SampledSound is null ? _clock / StAudio.ClocksPerTick : EnhancedSoundClock();
        if (sound == _soundClock) { return; }
        Audio.Advance((long)(sound - _soundClock));
        _soundClock = sound;
    }

    private ulong EnhancedSoundClock()
    {
        ulong elapsed = _clock - _soundBoardClock;
        if (elapsed == 0) { return _soundClock; }
        _soundBoardClock = _clock;
        _soundRemainder += elapsed * StAudio.EnhancedOscillatorHertz;
        ulong period = StAudio.ClocksPerTick * _boardClocksPerSecond;
        ulong ticks = _soundRemainder / period;
        _soundRemainder -= ticks * period;
        return _soundClock + ticks;
    }

    private bool SettleKeyboard(bool portsAwake = false)
    {
        ulong elapsed = _clock - _keyboardClock;
        if (elapsed == 0) { return false; }
        _keyboardClock = _clock;
        return RunKeyboard(elapsed, portsAwake);
    }

    private void RunSlice(ulong clock)
    {
        RunBlitter(clock);
        RunVideo(clock);
        ulong elapsed = clock - _clock;
        _clock = clock;
        if (elapsed == 0) { return; }

        SettleTimers(_portsAwake);
        SettleClock();
        if (SerialController is { } serial)
        {
            serial.RunTo(clock);
            Modem2?.Sender.Advance((int)elapsed);
            Serial2?.Sender.Advance((int)elapsed);
        }

        Microwire?.Advance((long)elapsed);
        if (_portsAwake) { Ports.PrinterPort.Advance((long)elapsed); }
        SettleFloppy();
        if (FloppyController.DataRequest && Dma.Transfer()) { HoldForDma(clock); }
        bool portPending = _portsAwake && RunPort(clock, clock - elapsed);
        SettleSound();
        bool aciaClocked = SettleKeyboard(_portsAwake);
        if (_portsAwake)
        {
            InputsChanged();
            _portsAwake = portPending
                || !Ports.SerialSender.IsIdle
                || !Ports.MidiSender.IsIdle
                || !Ports.PrinterPort.IsIdle
                || Modem2 is { Sender.IsIdle: false }
                || Serial2 is { Sender.IsIdle: false };
        }
        else if (_floppyInterrupt != FloppyController.InterruptRequest || (aciaClocked && _aciaInterrupt != AciaInterrupt))
        {
            InputsChanged();
        }
        else if (ControlUnit is { } unit)
        {
            SetControlLines(unit);
        }
    }

    private void SerialReadyChanged(bool channelB)
    {
        bool ready = (channelB ? Modem2 : Serial2)?.FarEndReady ?? true;
        SerialController?.SetModemInputs(channelB, carrierDetect: ready, clearToSend: ready);
        RequestPortWake();
    }

    private void WakePorts()
    {
        _portsAwake = true;
        Replan();
    }

    // The host publishes a wake independently of the deadline the board thread is computing.
    private void RequestPortWake() => Volatile.Write(ref _portWake, 1);

    private void AcceptPortWake()
    {
        if (Volatile.Read(ref _portWake) != 0 && Interlocked.Exchange(ref _portWake, 0) != 0) { WakePorts(); }
    }

    private void Replan() => _due = 0;

    // Moves the hard disk port's bytes that are due by a clock.
    private bool RunPort(ulong clock, ulong previous)
    {
        // An idle poll anchors the divider to that poll's clock, not the clock that will next transfer a byte.
        _portClock = Math.Max(_portClock, previous);
        while (_portClock <= clock)
        {
            if (!Dma.TransferPort(out bool usesMemory))
            {
                _portClock = clock;
                return false;
            }

            _portClock += ClocksPerPortByte;
            if (usesMemory) { HoldForDma(clock); }
        }

        return true;
    }

    private void HoldForDma(ulong clock)
    {
        BusHeldUntil = Math.Max(BusHeldUntil, clock) + DmaBurstClocks;
        Accelerator?.Empty();
    }

    /// <summary>
    ///  Says when a bus cycle of the 68000's ended, before which the blitter can't have the bus.
    /// </summary>
    /// <param name="clock">The board's clocks since power-up.</param>
    internal void EndProcessorCycle(ulong clock) => _processorClock = clock;

    private ulong BlitterSlot => NextSlot(Math.Max(_blitterClock, Math.Max(_processorClock, BusHeldUntil)));

    // The STE's blitter spends a slot on arbitration before its first cycle and another after its last; the Mega STE's
    // takes one more to start (Atari Wiki, "Blitter execution times", Blitter Starting Time). MPPView's own check of a
    // 32-cycle transfer, $FF8209 = $90 on an STE and later on a Mega STE, agrees. The Mega ST's isn't published.
    private int BlitterTakeSlots => !Glue.IsEnhanced ? 0 : Accelerator is null ? 1 : 2;

    private int BlitterReleaseSlots => Glue.IsEnhanced ? 1 : 0; // MPPView calibration: docs/AtariSTTiming.md.

    // Does the blitter's bus cycles that start by a clock, each after the video's of its slot.
    private void RunBlitter(ulong clock)
    {
        while (Blitter is { IsBusy: true } blitter)
        {
            ulong start = BlitterSlot;
            if (start > clock) { return; }
            if (_blitterTakingBus)
            {
                _blitterTakingBus = false;
                _blitterClock = BusHeldUntil = start + (ulong)(BlitterTakeSlots * StGlue.SlotClocks);
                continue;
            }

            RunVideo(start);
            blitter.Step();
            if (!blitter.IsBusy) { WakePorts(); }
            Accelerator?.Empty();
            _blitterClock = BusHeldUntil = start + StGlue.SlotClocks;
            if (--_blitterTurn == 0)
            {
                _blitterTurn = BlitterCycles;
                if (!blitter.IsHog) { _blitterClock += ProcessorTurn; }
            }

            if (!blitter.IsBusy) { BusHeldUntil += (ulong)(BlitterReleaseSlots * StGlue.SlotClocks); }
        }
    }

    /// <summary>
    ///  Reads a word for the blitter.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The word; 1s where nothing answers the chip.</returns>
    internal ushort BlitterRead(uint address)
    {
        StMemoryArea area = Area(address);
        return area switch
        {
            StMemoryArea.Ram when address >= ResetVectors => MemoryController.Read(address),
            StMemoryArea.Ram or StMemoryArea.Rom => ReadRom(address),
            StMemoryArea.Cartridge => ReadCartridge(address),
            _ => AnswersBlitter(area) ? ReadRegister(address, area, M68000DataStrobes.Word) : Undriven
        };
    }

    /// <summary>
    ///  Writes a word for the blitter; it is lost where nothing takes it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The word.</param>
    internal void BlitterWrite(uint address, ushort value)
    {
        StMemoryArea area = Area(address);
        byte high = (byte)(value >> 8);
        if (area == StMemoryArea.Ram)
        {
            if (address >= ResetVectors) { WriteMemory(address, M68000DataStrobes.Word, high, (byte)value, _clock); }
        }
        else if (AnswersBlitter(area))
        {
            if ((address & 0xFFE) is SyncModeOffset or ResolutionOffset) { Glue.BeforeWrite(isLate: false); }
            WriteRegister(address, area, M68000DataStrobes.Word, high, (byte)value);
        }
    }

    private static bool AnswersBlitter(StMemoryArea area) => area is StMemoryArea.MemoryController
        or StMemoryArea.Shifter
        or StMemoryArea.Dma
        or StMemoryArea.Sound
        or StMemoryArea.SampledSound
        or StMemoryArea.Controllers
        or StMemoryArea.Mfp;

    private void RunClock(ulong elapsed)
    {
        if (Clock is not { } clock) { return; }
        _crystalRemainder += elapsed * Rp5c15.CrystalHertz;
        if (_crystalRemainder >= _boardClocksPerSecond)
        {
            clock.Advance((long)(_crystalRemainder / _boardClocksPerSecond));
            _crystalRemainder %= _boardClocksPerSecond;
        }
    }

    // At clock 0 the first slot belongs to the first slice.
    private void CatchUpVideo()
    {
        if (_clock != 0) { RunVideo(_clock); }
    }

    private void RunVideo(ulong clock)
    {
        while (Glue.NextSlot <= clock)
        {
            if (Glue.NextSlot + StGlue.SlotClocks <= clock
                && SampledSound is null or { IsIdle: true }
                && Glue.QuietSlots is > 1 and int quiet)
            {
                int slots = (int)Math.Min((ulong)quiet, ((clock - Glue.NextSlot) / StGlue.SlotClocks) + 1);
                Shifter.Slots(slots);
                Glue.SkipSlots(slots);
                continue;
            }

            bool starts = Glue.Position == 0;
            bool enabled = Glue.DisplayEnabled;
            if (Glue.StartSlot())
            {
                MemoryController.StartFrame();
                RebaseVideoCounter();
                Shifter.StartFrame();
            }

            if (starts) { _changeClock = Glue.LineStart; }
            bool displaying = Glue.DisplayEnabled;
            if (displaying != enabled) { SetDisplay(displaying, Glue.NextSlot); }
            Shifter.Slot();
            if (SampledSound is { } sound)
            {
                SettleTimerBInput(Glue.NextSlot);
                sound.Slot(Glue.IsPastDisplay);
                SoundPlays(sound.IsActive, sound.TimerInput);
            }

            Glue.EndSlot();

            // A line that a mode change cut short can end with the display enabled.
            if (Glue.Position == 0 && displaying) { SetDisplay(isEnabled: false, Glue.NextSlot - StGlue.SlotClocks); }
        }

        SettleTimerBInput(clock);
    }

    private void SetDisplay(bool isEnabled, ulong clock)
    {
        SettleTimerBInput(clock);
        // A change back to the accepted level before the deadline cancels the short pulse.
        _timerBEdge = isEnabled == Mfp.TimerBInput ? ulong.MaxValue : Glue.NextSlot + TimerBDisplayDelay;
        if (isEnabled)
        {
            _previousVideoStart = _videoStart;
            _previousVideoEnd = _videoEnd;
            _videoStart = Glue.NextSlot;
        }
        else
        {
            _videoEnd = Glue.NextSlot;
            _videoLineSkip = 2u * MemoryController.LineOffset;
            MemoryController.EndLine();
        }
    }

    private void SettleTimerBInput(ulong clock)
    {
        if (clock < _timerBEdge) { return; }
        _timerBEdge = ulong.MaxValue;
        Mfp.TimerBInput = !Mfp.TimerBInput;
    }

    private void RebaseVideoCounter()
    {
        _videoStart = _videoEnd = Glue.NextSlot;
        _previousVideoStart = _previousVideoEnd = 0;
        _videoLineSkip = 0;
    }

    // See StGlue's timing references. The CPU sees the address before the last two slots' advances. Only a
    // shortened line can bring two runs of fetches into that interval; no per-slot counter history is needed.
    private uint RecentVideoBytes()
    {
        const ulong CounterDelay = 8; // Evidence and unknown off-slot sampling: docs/AtariSTTiming.md.
        ulong next = Glue.NextSlot;
        ulong first = Math.Max(next, CounterDelay) - CounterDelay;
        ulong end = Glue.DisplayEnabled ? next : _videoEnd;
        uint fetched = RecentBytes(_videoStart, end, first) + RecentBytes(_previousVideoStart, _previousVideoEnd, first);
        uint skipped = _videoEnd >= first ? _videoLineSkip : 0;
        return fetched + skipped;

        static uint RecentBytes(ulong start, ulong end, ulong first) =>
            (uint)((end - Math.Min(end, Math.Max(start, first))) / 2);
    }

    // Tells the 68901 whether the sampled sound plays.
    private void SoundPlays(bool isActive, bool timerInput)
    {
        if (_soundPlays != isActive)
        {
            _soundPlays = isActive;
            InputsChanged();
        }

        if (Mfp.TimerAInput != timerInput) { Mfp.TimerAInput = timerInput; }
    }

    // Runs the ACIAs and the keyboard's processor side by side, so that each sees the other's line change in time
    // however far the clock moved.
    private bool RunKeyboard(ulong elapsed, bool portsAwake)
    {
        if (_nextAciaClock > _clock)
        {
            RunKeyboardProcessor(elapsed);
            return false;
        }

        ulong reached = _clock - elapsed;
        do
        {
            RunKeyboardProcessor(_nextAciaClock - reached);
            reached = _nextAciaClock;
            _nextAciaClock += ClocksPerAciaClock;
            KeyboardAcia.ClockReceive(Keyboard.Sends);
            KeyboardAcia.ClockTransmit();
            MidiAcia.Tick();
            if (portsAwake) { Ports.MidiSender.Advance(1); }
        }
        while (_nextAciaClock <= _clock);

        RunKeyboardProcessor(_clock - reached);
        return true;
    }

    private void RunKeyboardProcessor(ulong clocks)
    {
        _keyboardRemainder += clocks * StKeyboard.CyclesPerSecond;
        if (_keyboardRemainder < _boardClocksPerSecond) { return; }
        ulong cycles = _keyboardRemainder / _boardClocksPerSecond;
        _keyboardRemainder -= cycles * _boardClocksPerSecond;
        Keyboard.Run((int)cycles);
    }

    private bool AciaInterrupt => KeyboardAcia.Interrupt || MidiAcia.Interrupt;

    // Gives the 68901 its lines.
    private void InputsChanged()
    {
        int lines = 0xFF & ~SerialLines;
        if ((Ports.PrinterPort.Lines & PrinterLines.Busy) == 0) { lines &= ~PrinterBusy; }
        _aciaInterrupt = AciaInterrupt;
        if (_aciaInterrupt) { lines &= ~AciaLine; }
        _floppyInterrupt = FloppyController.InterruptRequest;
        if (_floppyInterrupt || Dma.PortInterruptRequest) { lines &= ~DiskLine; }
        if (Blitter is { IsBusy: false }) { lines &= ~BlitterLine; }
        if (_isMonochrome != _soundPlays) { lines &= ~MonochromeLine; }
        if (Mfp.Inputs != (byte)lines) { Mfp.Inputs = (byte)lines; }
        if (ControlUnit is { } unit) { SetControlLines(unit); }
        _level = InterruptLevel;
    }

    private void SetControlLines(MegaSteControlUnit unit) =>
        unit.SetLines(Glue.HorizontalInterrupt, Glue.VerticalInterrupt,
            SerialController?.InterruptRequest == true, Mfp.InterruptRequest);

    private void PortAChanged()
    {
        byte port = SoundChip.PortA;
        int drive = (port & DriveAOff) == 0 ? 0 : (port & DriveBOff) == 0 ? 1 : -1;
        int side = (port & SideZero) != 0 ? 0 : 1;
        if (drive != FloppyController.SelectedDrive || side != FloppyController.Side)
        {
            SettleFloppy();
            Replan();
            FloppyController.SelectDrive(drive, side);
        }

        Ports.PortsChanged(SoundChip);
        AcceptPortWake();
    }

    private void SetDensity(byte value)
    {
        _density = value;
        FloppyController.IsHighDensity = value != 0;
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
    {
        BusResponse response = ReadCycle(address, access, out value);
        return Accelerator is { IsFast: true } accelerator
            ? accelerator.Accelerate(response, address & AddressMask, IsCached(address, access), isRead: true)
            : response;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, M68000BusAccess access, ushort value)
    {
        // A write to the switch itself ends at the speed it had.
        bool isFast = Accelerator?.IsFast == true;
        BusResponse response = WriteCycle(address, access, value);
        return isFast && Accelerator is { } accelerator
            ? accelerator.Accelerate(response, address & AddressMask, isCached: false, isRead: false)
            : response;
    }

    // Whether the Mega STE's cache takes a cycle's address.
    private bool IsCached(uint address, M68000BusAccess access) =>
        !access.IsInterruptAcknowledge && Area(address) is StMemoryArea.Ram or StMemoryArea.Rom;

    private BusResponse ReadCycle(uint address, M68000BusAccess access, out ushort value)
    {
        LastAddress = address;
        LastStrobes = access.Strobes;
        LastWasProgram = access.IsProgram;
        if (access.IsInterruptAcknowledge)
        {
            LastOperation = BusOperation.InterruptAcknowledge;
            BusResponse acknowledged = Acknowledge((int)(address >> 1) & 7, out value);
            LastValue = value;
            return acknowledged;
        }

        LastOperation = BusOperation.Read;
        address &= AddressMask;
        if (address < MemoryController.DirectLimit
            && address >= ResetVectors
            && (address >= SystemMemory || access.IsSupervisor))
        {
            LastValue = value = MemoryController.ReadDirect(address);
            return SlotResponse;
        }

        if (address >= _romStart && address < _romEnd && _rom.Length != StModel.BootRomSize)
        {
            LastValue = value = BinaryPrimitives.ReadUInt16BigEndian(_rom.AsSpan((int)(address & RomMask)));
            return BusResponse.Acknowledged;
        }

        LastValue = value = Undriven;
        StMemoryArea area = Area(address);
        if (IsForbidden(address, area, access) || IsPartOfWord(area, access)) { return BusResponse.BusError; }
        BusResponse response = SlotResponse;
        switch (area)
        {
            case StMemoryArea.Ram when address >= ResetVectors:
                // Nothing can change RAM before the CPU's slot, so an off-slot read returns the same word now.
                value = MemoryController.Read(address);
                break;
            case StMemoryArea.Ram:
            case StMemoryArea.Rom:
                value = ReadRom(address);
                response = BusResponse.Acknowledged;
                break;
            case StMemoryArea.Cartridge:
                value = ReadCartridge(address);
                response = BusResponse.Acknowledged;
                break;
            case StMemoryArea.None:
                return BusResponse.BusError.Delayed(Unanswered - ShortestCycle);
            default:
                SettleToRead(address, area);
                value = ReadRegister(address, area, access.Strobes);
                if (area != StMemoryArea.Shifter
                    && (area != StMemoryArea.Mfp || (address & 0x3E) is >= 0x2A and <= 0x2E))
                {
                    // The MFP's USART status/data reads can still latch a receive error.
                    InputsChanged();
                }

                response = RegisterResponse(area);
                break;
        }

        LastValue = value;
        return response;
    }

    private BusResponse WriteCycle(uint address, M68000BusAccess access, ushort value)
    {
        LastOperation = BusOperation.Write;
        LastAddress = address;
        LastStrobes = access.Strobes;
        LastValue = value;
        LastWasProgram = false;
        StMemoryArea area = Area(address);
        address &= AddressMask;
        if (IsForbidden(address, area, access)
            || IsPartOfWord(area, access)
            || address < ResetVectors
            || area is StMemoryArea.Rom or StMemoryArea.Cartridge)
        {
            return BusResponse.BusError;
        }

        if (area == StMemoryArea.None) { return BusResponse.BusError.Delayed(Unanswered - ShortestCycle); }

        // The 68000 puts a byte it writes on both halves of the bus.
        byte high = access.Strobes == M68000DataStrobes.Lower ? (byte)value : (byte)(value >> 8);
        byte low = access.Strobes == M68000DataStrobes.Upper ? (byte)(value >> 8) : (byte)value;
        if (area == StMemoryArea.Ram)
        {
            ulong clock = CycleClock;
            ulong slot = NextSlot(clock);
            WriteMemory(address, access.Strobes, high, low, slot);
            return BusResponse.AcknowledgedAfter((int)(slot - clock));
        }

        SettleToWrite(address, area, access.Strobes);
        if (area == StMemoryArea.Shifter && (address & 0xFF) < 0x60)
        {
            ulong slot = VideoWriteSlot;
            if (slot != _clock) { RunVideoAhead(slot); }
        }
        else if (area is StMemoryArea.Shifter or StMemoryArea.MemoryController)
        {
            AlignVideoWrite((int)(address - Registers) & ~1, area, high);
        }

        WriteRegister(address, area, access.Strobes, high, low);
        return area == StMemoryArea.Sound && !Glue.IsEnhanced && access.Strobes == M68000DataStrobes.Word
            ? SoundWordWriteResponse()
            : RegisterResponse(area);
    }

    // At 16 MHz a half-clock start can round up to a slot but still starts before it.
    private ulong VideoWriteSlot => NextSlot(CycleClock);

    // The Shifter and GST MCU see a write after the next video slot; the ST's GLUE sees it at the start.
    private void AlignVideoWrite(int offset, StMemoryArea area, byte high)
    {
        bool isMode = offset is SyncModeOffset or ResolutionOffset;
        if (!isMode && area != StMemoryArea.Shifter) { return; }
        ulong slot = VideoWriteSlot;
        bool isLate = slot != _clock;
        if (isMode) { Glue.BeforeWrite(isLate); }
        if (!isLate) { return; }
        if (!Glue.IsEnhanced)
        {
            if (offset == SyncModeOffset) { return; }
            if (isMode) { Glue.Resolution = (byte)(high & 3); }
        }

        RunVideoAhead(slot);
    }

    // Nothing else can use the bus before the 68000's cycle ends.
    private void RunVideoAhead(ulong slot)
    {
        Settle();
        Replan();
        RunVideo(slot);
        _level = InterruptLevel;
    }

    private void SettleToRead(uint address, StMemoryArea area)
    {
        switch (area)
        {
            case StMemoryArea.MemoryController when (address & 0xFFE) is 0x204 or 0x206 or 0x208:
                // Where an off-slot counter read samples is unknown; keep sampling at the start.
                CatchUpVideo();
                break;
            case StMemoryArea.Mfp when ((address >> 1) & 0x1F) is >= 0x0F and <= 0x12:
                SettleTimers();
                break;
            case StMemoryArea.Dma:
                SettleFloppy();
                break;
            case StMemoryArea.Acia:
                SettleKeyboard();
                break;
            case StMemoryArea.Clock:
                SettleClock();
                break;
        }
    }

    private void SettleToWrite(uint address, StMemoryArea area, M68000DataStrobes strobes)
    {
        switch (area)
        {
            case StMemoryArea.Shifter:
                CatchUpVideo();
                if ((address & 0xFF) >= 0x60) { Replan(); }
                return;
            case StMemoryArea.Sound:
                if ((address & 2) == 0 || (strobes & M68000DataStrobes.Upper) == 0) { return; }
                SettleSound();
                return;
            case StMemoryArea.Clock:
                SettleClock();
                return;
            default:
                Settle();
                break;
        }

        Replan();
    }

    /// <summary>
    ///  Gets what answers an address.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>The area. The first 8 bytes, which read as the ROM's, are memory's.</returns>
    public StMemoryArea Area(uint address)
    {
        address &= AddressMask;
        return address switch
        {
            < StMemoryController.AddressSpace => StMemoryArea.Ram,
            _ when address >= _romStart && address < _romEnd => StMemoryArea.Rom,
            < CartridgeStart => StMemoryArea.None,
            < EndOfCartridge => StMemoryArea.Cartridge,
            < Registers => StMemoryArea.None,
            _ => (address - Registers) switch
            {
                < 0x010 => StMemoryArea.MemoryController,
                >= 0x200 and < 0x210 => StMemoryArea.MemoryController,
                >= 0x240 and < 0x280 => StMemoryArea.Shifter,
                >= 0x604 and < 0x608 => StMemoryArea.Dma,
                >= 0x608 and < 0x610 => StMemoryArea.MemoryController,
                >= 0x800 and < 0x900 => StMemoryArea.Sound,
                >= SampledSoundOffset and < 0x940 when SampledSound is not null => StMemoryArea.SampledSound,
                >= ControllersOffset and < 0x1224 when SampledSound is not null => StMemoryArea.Controllers,
                >= 0xA00 and < 0xA40 when Blitter is not null => StMemoryArea.Blitter,
                >= 0xC80 and < 0xC88 when SerialController is not null => StMemoryArea.SerialController,
                >= 0xE00 and < 0xE10 when ControlUnit is not null => StMemoryArea.ControlUnit,
                >= 0xE20 and < 0xE30 when Accelerator is not null => StMemoryArea.Accelerator,
                >= 0x7A00 and < 0x7A40 => StMemoryArea.Mfp,
                >= 0x7C20 and < 0x7C40 when Clock is not null => StMemoryArea.Clock,
                >= 0x7C00 and < 0x7E00 => StMemoryArea.Acia,
                _ => StMemoryArea.None
            }
        };
    }

    /// <summary>
    ///  Reads the byte the 68000 would read at an address in supervisor mode, without side effects.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>The byte; <c>$FF</c> where nothing answers.</returns>
    /// <remarks>
    ///  <para>
    ///   A byte of the disk DMA's words, which the 68000 can't read alone, is its half of the word.
    ///  </para>
    /// </remarks>
    public byte Peek(uint address)
    {
        address &= AddressMask;
        StMemoryArea area = Area(address);
        SettleToRead(address, area);
        int offset = (int)(address - Registers);
        ushort word = area switch
        {
            StMemoryArea.Ram when address >= ResetVectors => MemoryController.Read(address),
            StMemoryArea.Ram or StMemoryArea.Rom => ReadRom(address),
            StMemoryArea.Cartridge => ReadCartridge(address),
            StMemoryArea.Sound when (offset & 2) == 0 => (ushort)((SoundChip.Read() << 8) | 0xFF),
            StMemoryArea.Mfp => (ushort)(0xFF00 | Mfp.Peek(offset >> 1)),
            StMemoryArea.Acia => (ushort)((Acia(offset).Peek(offset >> 1) << 8) | 0xFF),
            StMemoryArea.Dma => (offset & 2) == 0 ? (ushort)(0xFF00 | Dma.PeekData()) : (ushort)(0xFF00 | Dma.Status),
            StMemoryArea.Controllers => ReadControllers(offset & ~1),
            StMemoryArea.MemoryController
                or StMemoryArea.ControlUnit
                or StMemoryArea.Accelerator
                or StMemoryArea.Shifter
                or StMemoryArea.Blitter
                or StMemoryArea.Clock
                or StMemoryArea.SampledSound => ReadRegister(address, area, M68000DataStrobes.Word),

            _ => Undriven
        };

        return (address & 1) == 0 ? (byte)(word >> 8) : (byte)word;
    }

    /// <summary>
    ///  Writes a byte of main memory where the 68000 reads it, for a debugger.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether main memory answers the address.</returns>
    public bool TryPoke(uint address, byte value)
    {
        if (!CanPoke(address)) { return false; }
        CatchUpBeforeRamWrite(address, _clock);
        MemoryController.Ram[MemoryController.Index(address) | (int)(address & 1)] = value;
        return true;
    }

    /// <summary>
    ///  Gets whether there is main memory at an address, to write.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>Whether there is.</returns>
    internal bool CanPoke(uint address)
    {
        address &= AddressMask;
        return Area(address) == StMemoryArea.Ram && address >= ResetVectors && MemoryController.Index(address) >= 0;
    }

    // What only a program in supervisor mode may use.
    private static bool IsForbidden(uint address, StMemoryArea area, M68000BusAccess access) =>
        !access.IsSupervisor && (address < SystemMemory || area > StMemoryArea.Cartridge);

    private static bool IsPartOfWord(StMemoryArea area, M68000BusAccess access) =>
        area == StMemoryArea.Dma && access.Strobes != M68000DataStrobes.Word;

    // Ends an interrupt acknowledge, with the GLUE's autovectors or the 68901's vector.
    private BusResponse Acknowledge(int level, out ushort value)
    {
        value = Undriven;
        if (level == 5 && SerialController is { } serial)
        {
            value = (ushort)(0xFF00 | serial.InterruptVector);
            return RegisterResponse(StMemoryArea.SerialController);
        }

        if (level != 6)
        {
            // The control unit's own, 1 and 3, wait until a program ends them.
            if (level is 2 or 4)
            {
                CatchUpVideo();
                Replan();
                Glue.Acknowledge(level);
                InputsChanged();
            }

            return PeripheralResponse;
        }

        if (!Mfp.TryAcknowledge(out byte vector)) { return BusResponse.BusError.Delayed(Unanswered - ShortestCycle); }
        value = (ushort)(0xFF00 | vector);
        _level = InterruptLevel;
        // The SCU takes the changed MFP line on the next slice, not during the acknowledge.
        if (ControlUnit is not null) { Replan(); }

        // The modeled level-6 completion happens to match register access; see docs/AtariSTTiming.md.
        return RegisterResponse(StMemoryArea.Mfp);
    }

    private ushort ReadRom(uint address)
    {
        // The three pairs of 32 KB chips each have a select line for 64 KB; the boot ROM's pair has the first.
        int offset = (int)(address & RomMask);
        if (_rom.Length == StModel.BootRomSize)
        {
            if (offset >= RomSelectSize) { return Undriven; }
            offset &= StModel.BootRomSize - 1;
        }

        return BinaryPrimitives.ReadUInt16BigEndian(_rom.AsSpan(offset));
    }

    private ushort ReadCartridge(uint address) =>
        CartridgePort.Cartridge?.Read((int)(address - CartridgeStart) & ~1) ?? Undriven;

    private void WriteMemory(uint address, M68000DataStrobes strobes, byte high, byte low, ulong slot)
    {
        int index = MemoryController.Index(address);
        if (index < 0) { return; }
        CatchUpBeforeRamWrite(address, slot);
        if ((strobes & M68000DataStrobes.Upper) != 0) { MemoryController.Ram[index] = high; }
        if ((strobes & M68000DataStrobes.Lower) != 0) { MemoryController.Ram[index + 1] = low; }
    }

    // DMA and the blitter are already at a video boundary; only the 68000 (or debugger) can run ahead of it.
    private void CatchUpBeforeRamWrite(uint address, ulong slot)
    {
        ulong next = Glue.NextSlot;
        if (next <= slot && MemoryController.CouldFetch(address, ((slot - next) / StGlue.SlotClocks) + 1))
        {
            CatchUpVideo();
        }

        // Check the next fetch only after catching up, so both board paths make the same decision.
        if (slot != _clock && (SampledSound is { IsIdle: false } || MemoryController.CouldFetch(address, 1)))
        {
            RunVideoAhead(slot);
        }
    }

    private ushort ReadRegister(uint address, StMemoryArea area, M68000DataStrobes strobes)
    {
        int offset = (int)(address - Registers) & ~1;
        bool upper = (strobes & M68000DataStrobes.Upper) != 0;
        bool lower = (strobes & M68000DataStrobes.Lower) != 0;
        switch (area)
        {
            case StMemoryArea.MemoryController when offset == SyncModeOffset:
                return (ushort)(((0xFC | Glue.SyncMode) << 8) | 0xFF);
            case StMemoryArea.MemoryController when offset == DensityOffset && ControlUnit is not null:
                return (ushort)(0xFFFC | _density);
            case StMemoryArea.MemoryController when offset is 0x204 or 0x206 or 0x208:
                return (ushort)(0xFF00 | MemoryController.ReadVideoCounter(offset | 1, RecentVideoBytes()));
            case StMemoryArea.MemoryController:
                return (ushort)(0xFF00 | MemoryController.ReadRegister(offset | 1));
            case StMemoryArea.Shifter:
                return Shifter.Read(offset);
            case StMemoryArea.Dma when (offset & 2) == 0:
                // A blitter read can acknowledge a disk without the processor read's input sample.
                WakePorts();
                return (ushort)(0xFF00 | Dma.ReadData());
            case StMemoryArea.Dma:
                return (ushort)(0xFF00 | Dma.Status);

            // A1 is the sound chip's BC1 for a read: without it the chip isn't read.
            case StMemoryArea.Sound:
                return (ushort)(((upper && (offset & 2) == 0 ? SoundChip.Read() : 0xFF) << 8) | 0xFF);
            case StMemoryArea.Mfp:
                return (ushort)(0xFF00 | (lower ? Mfp.Read(offset >> 1) : 0xFF));
            case StMemoryArea.Blitter:
                return Blitter?.Read(offset & BlitterMask) ?? Undriven;
            case StMemoryArea.SampledSound:
                return ReadSound(offset);
            case StMemoryArea.Controllers:
                ushort lines = ReadControllers(offset);
                if (offset == DirectionsOffset && lower) { Controllers?.Release(); }
                return lines;
            case StMemoryArea.SerialController:
                return (ushort)(0xFF00 | (lower ? ReadSerial(offset) : 0xFF));
            case StMemoryArea.ControlUnit:
                return (ushort)(0xFF00 | (ControlUnit?.Read((offset >> 1) & 7) ?? 0xFF));
            case StMemoryArea.Accelerator:
                return (ushort)(0xFF00 | (Accelerator?.Control ?? 0xFF));
            case StMemoryArea.Clock:
                return (ushort)(0xFFF0 | (Clock?.Read(offset >> 1) ?? 0xF));
            default:
                return (ushort)(((upper ? Acia(offset).Read(offset >> 1) : 0xFF) << 8) | 0xFF);
        }
    }

    // The STE's controllers, or the Mega STE's switches.
    private ushort ReadControllers(int offset) => Controllers is { } controllers
        ? controllers.Read(offset - ControllersOffset)
        : offset == ControllersOffset ? Switches : Undriven;

    private byte ReadSerial(int offset)
    {
        if (SerialController is not { } serial) { return 0xFF; }
        bool channelB = (offset & 4) != 0;
        return (offset & 2) == 0 ? serial.ReadControl(channelB) : serial.ReadData(channelB);
    }

    private void WriteSerial(int offset, byte value)
    {
        if (SerialController is not { } serial) { return; }
        bool channelB = (offset & 4) != 0;
        if ((offset & 2) == 0) { serial.WriteControl(channelB, value); }
        else { serial.WriteData(channelB, value); }
    }

    private ushort ReadSound(int offset)
    {
        int register = offset - SampledSoundOffset;
        return offset switch
        {
            MicrowireData => Microwire?.Data ?? Undriven,
            MicrowireMask => Microwire?.Mask ?? Undriven,
            _ when SampledSound is { } sound => (ushort)((sound.Read(register) << 8) | sound.Read(register + 1)),
            _ => Undriven
        };
    }

    private void WriteRegister(uint address, StMemoryArea area, M68000DataStrobes strobes, byte high, byte low)
    {
        int offset = (int)(address - Registers) & ~1;
        bool upper = (strobes & M68000DataStrobes.Upper) != 0;
        bool lower = (strobes & M68000DataStrobes.Lower) != 0;
        switch (area)
        {
            case StMemoryArea.MemoryController when offset == SyncModeOffset:
                if (upper) { Glue.SyncMode = (byte)(high & 3); }
                break;
            case StMemoryArea.MemoryController when offset == DensityOffset && ControlUnit is not null:
                if (lower) { SetDensity((byte)(low & 3)); }
                break;
            case StMemoryArea.MemoryController when lower && Glue.IsEnhanced && offset is 0x204 or 0x206 or 0x208:
                MemoryController.WriteVideoCounter(offset | 1, low, RecentVideoBytes());
                break;
            case StMemoryArea.MemoryController:
                if (lower) { MemoryController.WriteRegister(offset | 1, low); }
                break;
            case StMemoryArea.Shifter when Glue.IsEnhanced && offset == 0x264:
                Shifter.WriteScroll(lower ? low : high, prefetch: lower);
                break;
            case StMemoryArea.Shifter:
                Shifter.Write(offset, (ushort)((high << 8) | low));
                Glue.Resolution = Shifter.Resolution;
                break;
            case StMemoryArea.SampledSound when offset == MicrowireData:
                Microwire?.WriteData((ushort)((high << 8) | low));
                break;
            case StMemoryArea.SampledSound when offset == MicrowireMask:
                Microwire?.WriteMask((ushort)((high << 8) | low));
                break;
            case StMemoryArea.SampledSound when lower && SampledSound is { } sound:
                sound.Write((offset | 1) - SampledSoundOffset, low);
                SoundPlays(sound.IsActive, sound.TimerInput);
                break;
            case StMemoryArea.Controllers when lower && offset == DirectionsOffset:
                Controllers?.Drive(low);
                break;
            case StMemoryArea.Dma when (offset & 2) == 0:
                Dma.WriteData(low);
                WakePorts();
                break;
            case StMemoryArea.Dma:
                Dma.WriteMode((ushort)((high << 8) | low));
                WakePorts();
                break;
            case StMemoryArea.Sound when upper && (offset & 2) == 0:
                SoundChip.LatchAddress(high);
                break;
            case StMemoryArea.Sound when upper:
                SoundChip.Write(high);
                PortAChanged();
                break;
            case StMemoryArea.Mfp when lower:
                Mfp.Write(offset >> 1, low);
                break;
            case StMemoryArea.Blitter when Blitter is { } blitter:
                if (blitter.Write(offset & BlitterMask, (ushort)((high << 8) | low), upper, lower))
                {
                    // The 68000 has the cycle after this one's.
                    _blitterClock = NextSlot(_clock) + (2 * StGlue.SlotClocks);
                    _blitterTurn = BlitterCycles;
                    _blitterTakingBus = BlitterTakeSlots != 0;
                }

                break;
            case StMemoryArea.SerialController when lower:
                WriteSerial(offset, low);
                break;
            case StMemoryArea.ControlUnit when lower:
                ControlUnit?.Write((offset >> 1) & 7, low);
                break;
            case StMemoryArea.Accelerator when lower && Accelerator is { } accelerator:
                accelerator.Control = low;
                break;
            case StMemoryArea.Clock when lower:
                Clock?.Write(offset >> 1, low);
                break;
            case StMemoryArea.Acia when upper:
                Acia(offset).Write(offset >> 1, high);
                break;
        }

        InputsChanged();
    }

    // The keyboard's 6850 is at $FFFC00 and $FFFC02 and the MIDI ports' at $FFFC04 and $FFFC06, chosen by A2.
    private Acia6850 Acia(int offset) => (offset & 4) == 0 ? KeyboardAcia : MidiAcia;

    // Sommarhack has room for two waits in six consecutive word writes. Keep the existing waits for the first two
    // writes (including an isolated longword), and keep reads and byte writes on their old path. See AtariSTTiming.md.
    private BusResponse SoundWordWriteResponse()
    {
        ulong clock = CycleClock;
        if (clock != _nextSoundWord) { _soundWordWaits = 2; }

        int wait = 0;
        if (_soundWordWaits > 0)
        {
            _soundWordWaits--;
            wait = ChipWait;
        }

        _nextSoundWord = clock + (uint)(ShortestCycle + wait);
        return BusResponse.AcknowledgedAfter(wait);
    }

    private BusResponse RegisterResponse(StMemoryArea area) => area switch
    {
        StMemoryArea.Acia or StMemoryArea.Clock => PeripheralResponse,
        // GST MCU drawing ST-4081 Rev A, sheets 3, 7 and 8: one wait on each PSG access.
        StMemoryArea.Sound when Glue.IsEnhanced => BusResponse.AcknowledgedAfter(1),
        StMemoryArea.Mfp or StMemoryArea.Sound or StMemoryArea.SerialController => BusResponse.AcknowledgedAfter(ChipWait),
        _ => SlotResponse
    };

    // The board's clock a cycle of the 68000's starts at: its next, if the 68000 is halfway through one.
    private ulong CycleClock => Accelerator?.StartsHalfway == true ? _clock + 1 : _clock;

    // Waits for the 68000's next slot.
    private BusResponse SlotResponse => BusResponse.AcknowledgedAfter((int)((0UL - CycleClock) & (StGlue.SlotClocks - 1)));

    private static ulong NextSlot(ulong clock) => (clock + StGlue.SlotClocks - 1) & ~(StGlue.SlotClocks - 1UL);

    // Waits for the first of E's falls at least ten clocks on.
    private BusResponse PeripheralResponse
    {
        get
        {
            int sinceFall = (int)(CycleClock % ClocksPerECycle);
            int clocks = sinceFall == 0 ? ClocksPerECycle : (2 * ClocksPerECycle) - sinceFall;
            return BusResponse.Peripheral.Delayed(clocks - ShortestCycle);
        }
    }
}
