// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;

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
///   The STE has its ROM at <c>$E00000</c>, sampled sound (<see cref="StSampledSound"/>) with a volume control on a
///   serial line (<see cref="StMicrowire"/>), and two controller ports (<see cref="StControllerPorts"/>). While sound
///   plays, the monochrome monitor's line is inverted at the 68901, and its timer A has the sound for its input [6].
///   Its 68000 has another clock than its sound, 8.021 or 8.054 MHz against 8.011 [6]; both have the ST's 8.011 here.
///  </para>
///  <para>
///   The interrupts are the GLUE's two, levels 2 and 4, which have the 68000's autovectors, and the 68901's, level 6,
///   which gives a vector of its own [1, section 10]. The 68901's lines are, from bit 7: the monochrome monitor's
///   detect, low with one; RI; the floppy controller's interrupt, low; the two 6850s', low; the blitter's, high while
///   it is busy [5] and on a model without one; CTS; DCD; and the printer's BUSY. Its timer B counts the display's
///   lines [1, section 5.2]. The last three are the ports' (<see cref="StPorts"/>).
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>520ST and 1040ST Service Manual</em> (Atari), with schematic C070112 (1985); [3] <em>M68000
///   Microprocessors User's Manual</em>, revision 8 (Motorola, 1993), appendix B; [4] schematic C100166 of the Mega ST
///   (Atari, 19 February 1987); [5] <em>User Manual for the Atari ST Bit-Block Transfer Processor (BLiTTER)</em>
///   (Atari, 17 June 1987), section 4.6; [6] schematic C300780-001 of the STE (Atari, 3 October 1989), sheets 1 to 5,
///   and <em>STE Developer Addendum</em> (Atari, 25 May 1989).
///  </para>
/// </remarks>
public sealed class StBus : ISignaledBus<uint, ushort, M68000BusAccess>
{
    /// <summary>
    ///  The size of a cartridge's ROM.
    /// </summary>
    public const int CartridgeSize = 0x2_0000;

    private const uint AddressMask = 0xFF_FFFF;
    private const uint CartridgeStart = 0xFA_0000;
    private const uint EndOfCartridge = 0xFC_0000;
    private const uint Registers = 0xFF_8000;
    private const int BlitterMask = 0x3E;
    private const int SyncModeOffset = 0x20A;
    private const uint SystemMemory = 0x800;
    private const uint ResetVectors = 8;
    private const int MicrowireData = 0x922;
    private const int MicrowireMask = 0x924;
    private const int SampledSoundOffset = 0x900;
    private const int ControllersOffset = 0x1200;
    private const int DirectionsOffset = 0x1202;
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
    private const int ClocksPerAciaClock = 16;
    private const int MidiClocksPerCharacter = 160;

    // The 68901's lines, all high but those pulled low.
    private const byte BlitterLine = 0x08;
    private const byte AciaLine = 0x10;
    private const byte DiskLine = 0x20;

    // CTS, DCD and BUSY, held low by the devices on the ports.
    private const byte PortLines = 0x07;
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
    private byte[] _cartridge = [];
    private ulong _clock;
    private ulong _timerRemainder;
    private ulong _keyboardRemainder;
    private ulong _soundClock;
    private ulong _portClock;
    private ulong _nextAciaClock = ClocksPerAciaClock;
    private ulong _changeClock;
    private ulong _crystalRemainder;

    // Where the blitter next takes the bus, the cycles left of its turn, and where the 68000's last cycle ends.
    private ulong _blitterClock;
    private int _blitterTurn;
    private bool _soundPlays;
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

        _rom = rom.ToArray();
        _romStart = model.TosAddress;
        _romEnd = _romStart + (uint)model.TosSize;
        _isMonochrome = monitor == StMonitor.Monochrome;
        MemoryController = new(memory, model.IsEnhanced);
        Shifter = new(MemoryController, Glue, monitor, model.IsEnhanced);
        Dma = new(MemoryController, FloppyController);
        if (model.IsEnhanced)
        {
            SampledSound = new(MemoryController);
            Microwire = new();
            Controllers = new();
        }

        Audio = new(SoundChip, SampledSound, Microwire?.Volume);
        Keyboard = new(keyboardRom, KeyboardAcia);
        Ports = new(Mfp, MidiAcia);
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
    public StGlue Glue { get; } = new();

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public StShifter Shifter { get; }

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
    public WesternDigitalFloppyDiskController FloppyController { get; } =
        new((int)StMachine.ClocksPerSecond, wd1772: true) { LastCylinder = LastCylinder };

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
    ///  Gets the interrupt level the board requests: 6 for the 68901, 4 for vertical and 2 for horizontal blanking.
    /// </summary>
    public int InterruptLevel =>
        Mfp.InterruptRequest ? 6 : Glue.VerticalInterrupt ? 4 : Glue.HorizontalInterrupt ? 2 : 0;

    /// <summary>
    ///  Gets the clock <see cref="InterruptLevel"/> is taken to be from: a blanking interrupt's is its line's start.
    /// </summary>
    internal ulong InterruptClock => Mfp.InterruptRequest ? _clock : _changeClock;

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
    ///  Puts a cartridge's ROM in the port, or takes it out.
    /// </summary>
    /// <param name="rom">Up to 128 KB, high byte first, copied; empty for none.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is larger, or an odd number of bytes.</exception>
    public void SetCartridge(ReadOnlySpan<byte> rom)
    {
        if (rom.Length > CartridgeSize || (rom.Length & 1) != 0)
        {
            throw new ArgumentException("A cartridge has an even number of bytes, up to 128K.", nameof(rom));
        }

        _cartridge = rom.ToArray();
    }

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
                StMachine.ClocksPerSecond,
                () => _clock);

            _hardDisks.Add(disk);
            Dma.Adapters.Add(new(number, disk.Drive));
        }
    }

    /// <summary>
    ///  Resets what the reset line reaches, as the reset switch and the <c>RESET</c> instruction do: every chip but the
    ///  6850s and the clock, which have no reset pin, and the STE's LMC1992, which is taken to have none. Memory and
    ///  its configuration stay (<see cref="StMemoryController"/>).
    /// </summary>
    public void Reset()
    {
        MemoryController.Reset();
        Glue.Reset();
        Shifter.Reset();
        Mfp.Reset();
        SoundChip.Reset();
        FloppyController.Reset();
        Dma.Reset();
        Blitter?.Reset();
        SampledSound?.Reset();
        Microwire?.Reset();
        Controllers?.Reset();
        SoundPlays(isActive: false, timerInput: false);
        Glue.FetchesAhead = false;
        Keyboard.Reset();
        PortAChanged();
        InputsChanged();
    }

    /// <summary>
    ///  Runs the video, the 68901, the disks, the sound chip, the serial lines and the keyboard to a clock.
    /// </summary>
    /// <param name="clock">The 68000 clocks since power-up.</param>
    public void RunTo(ulong clock)
    {
        RunBlitter(clock);
        RunVideo(clock);
        ulong elapsed = clock - _clock;
        _clock = clock;
        if (elapsed == 0) { return; }

        _timerRemainder += elapsed * TimerClock;
        if (_timerRemainder >= StMachine.ClocksPerSecond)
        {
            int clocks = (int)(_timerRemainder / StMachine.ClocksPerSecond);
            Mfp.Advance(clocks);
            Ports.SerialSender.Advance(clocks);
            _timerRemainder %= StMachine.ClocksPerSecond;
        }

        RunClock(elapsed);
        Microwire?.Advance((long)elapsed);
        FloppyController.Advance((long)elapsed);
        if (Dma.Transfer()) { HoldForDma(clock); }
        RunPort(clock);
        ulong sound = clock / StAudio.ClocksPerTick;
        Audio.Advance((long)(sound - _soundClock));
        _soundClock = sound;
        RunKeyboard(elapsed);
        InputsChanged();
    }

    // Moves the hard disk port's bytes that are due by a clock.
    private void RunPort(ulong clock)
    {
        while (_portClock <= clock)
        {
            if (!Dma.TransferPort(out bool usesMemory))
            {
                _portClock = clock;
                return;
            }

            _portClock += ClocksPerPortByte;
            if (usesMemory) { HoldForDma(clock); }
        }
    }

    private void HoldForDma(ulong clock) => BusHeldUntil = Math.Max(BusHeldUntil, clock) + DmaBurstClocks;

    /// <summary>
    ///  Says when a bus cycle of the 68000's ended, before which the blitter can't have the bus.
    /// </summary>
    /// <param name="clock">The 68000 clocks since power-up.</param>
    internal void EndProcessorCycle(ulong clock) => _processorClock = clock;

    // Does the blitter's bus cycles that start by a clock, each after the video's of its slot.
    private void RunBlitter(ulong clock)
    {
        while (Blitter is { IsBusy: true } blitter)
        {
            ulong start = NextSlot(Math.Max(_blitterClock, Math.Max(_processorClock, BusHeldUntil)));
            if (start > clock) { return; }
            RunVideo(start);
            blitter.Step();
            _blitterClock = BusHeldUntil = start + StGlue.SlotClocks;
            if (--_blitterTurn == 0)
            {
                _blitterTurn = BlitterCycles;
                if (!blitter.IsHog) { _blitterClock += ProcessorTurn; }
            }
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
            if (address >= ResetVectors) { WriteMemory(address, M68000DataStrobes.Word, high, (byte)value); }
        }
        else if (AnswersBlitter(area))
        {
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
        if (_crystalRemainder >= StMachine.ClocksPerSecond)
        {
            clock.Advance((long)(_crystalRemainder / StMachine.ClocksPerSecond));
            _crystalRemainder %= StMachine.ClocksPerSecond;
        }
    }

    private void RunVideo(ulong clock)
    {
        while (Glue.NextSlot <= clock)
        {
            bool starts = Glue.Position == 0;
            bool enabled = Glue.DisplayEnabled;
            if (Glue.StartSlot())
            {
                MemoryController.StartFrame();
                Shifter.StartFrame();
            }

            if (starts) { _changeClock = Glue.LineStart; }
            if (Glue.DisplayEnabled != enabled) { SetDisplay(Glue.DisplayEnabled); }
            Shifter.Slot();
            if (SampledSound is { } sound)
            {
                sound.Slot(Glue.IsPastDisplay);
                SoundPlays(sound.IsActive, sound.TimerInput);
            }

            Glue.EndSlot();

            // A line that a mode change cut short can end with the display enabled.
            if (Glue.Position == 0 && Mfp.TimerBInput) { SetDisplay(isEnabled: false); }
        }
    }

    private void SetDisplay(bool isEnabled)
    {
        Mfp.TimerBInput = isEnabled;
        if (!isEnabled) { MemoryController.EndLine(); }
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

    private void RunKeyboard(ulong elapsed)
    {
        while (_nextAciaClock <= _clock)
        {
            _nextAciaClock += ClocksPerAciaClock;
            KeyboardAcia.ClockReceive(Keyboard.Sends);
            KeyboardAcia.ClockTransmit();
            MidiAcia.Tick();
            Ports.MidiSender.Advance(1);
        }

        _keyboardRemainder += elapsed * StKeyboard.CyclesPerSecond;
        while (_keyboardRemainder >= StMachine.ClocksPerSecond)
        {
            _keyboardRemainder -= StMachine.ClocksPerSecond;
            Keyboard.StepCycle();
        }
    }

    // Gives the 68901 its lines.
    private void InputsChanged()
    {
        int lines = 0xFF & ~PortLines;
        if (KeyboardAcia.Interrupt || MidiAcia.Interrupt) { lines &= ~AciaLine; }
        if (FloppyController.InterruptRequest || Dma.PortInterruptRequest) { lines &= ~DiskLine; }
        if (Blitter is { IsBusy: false }) { lines &= ~BlitterLine; }
        if (_isMonochrome != _soundPlays) { lines &= ~MonochromeLine; }
        if (Mfp.Inputs != (byte)lines) { Mfp.Inputs = (byte)lines; }
    }

    private void PortAChanged()
    {
        byte port = SoundChip.PortA;
        int drive = (port & DriveAOff) == 0 ? 0 : (port & DriveBOff) == 0 ? 1 : -1;
        FloppyController.SelectDrive(drive, (port & SideZero) != 0 ? 0 : 1);
        Ports.PortsChanged(SoundChip);
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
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
        LastValue = value = Undriven;
        StMemoryArea area = Area(address);
        address &= AddressMask;
        if (IsForbidden(address, area, access) || IsPartOfWord(area, access)) { return BusResponse.BusError; }
        BusResponse response = SlotResponse;
        switch (area)
        {
            case StMemoryArea.Ram when address >= ResetVectors:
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
                value = ReadRegister(address, area, access.Strobes);
                InputsChanged();
                response = RegisterResponse(area);
                break;
        }

        LastValue = value;
        return response;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, M68000BusAccess access, ushort value)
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
            WriteMemory(address, access.Strobes, high, low);
            return SlotResponse;
        }

        WriteRegister(address, area, access.Strobes, high, low);
        return RegisterResponse(area);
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
                >= SampledSoundOffset and < 0x926 when SampledSound is not null => StMemoryArea.SampledSound,
                >= ControllersOffset and < 0x1224 when Controllers is not null => StMemoryArea.Controllers,
                >= 0xA00 and < 0xA40 when Blitter is not null => StMemoryArea.Blitter,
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
            StMemoryArea.Controllers => Controllers?.Read((offset & ~1) - ControllersOffset) ?? Undriven,
            StMemoryArea.MemoryController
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
        if (level != 6)
        {
            Glue.Acknowledge(level);
            return PeripheralResponse;
        }

        if (!Mfp.TryAcknowledge(out byte vector)) { return BusResponse.BusError.Delayed(Unanswered - ShortestCycle); }
        value = (ushort)(0xFF00 | vector);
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

    private ushort ReadCartridge(uint address)
    {
        int offset = (int)(address - CartridgeStart) & ~1;
        return offset < _cartridge.Length ? BinaryPrimitives.ReadUInt16BigEndian(_cartridge.AsSpan(offset)) : Undriven;
    }

    private void WriteMemory(uint address, M68000DataStrobes strobes, byte high, byte low)
    {
        int index = MemoryController.Index(address);
        if (index < 0) { return; }
        if ((strobes & M68000DataStrobes.Upper) != 0) { MemoryController.Ram[index] = high; }
        if ((strobes & M68000DataStrobes.Lower) != 0) { MemoryController.Ram[index + 1] = low; }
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
            case StMemoryArea.MemoryController:
                return (ushort)(0xFF00 | MemoryController.ReadRegister(offset | 1));
            case StMemoryArea.Shifter:
                return Shifter.Read(offset);
            case StMemoryArea.Dma:
                return (ushort)(0xFF00 | ((offset & 2) == 0 ? Dma.ReadData() : Dma.Status));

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
                ushort lines = Controllers?.Read(offset - ControllersOffset) ?? Undriven;
                if (offset == DirectionsOffset && lower) { Controllers?.Release(); }
                return lines;
            case StMemoryArea.Clock:
                return (ushort)(0xFFF0 | (Clock?.Read(offset >> 1) ?? 0xF));
            default:
                return (ushort)(((upper ? Acia(offset).Read(offset >> 1) : 0xFF) << 8) | 0xFF);
        }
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
            case StMemoryArea.MemoryController:
                if (lower) { MemoryController.WriteRegister(offset | 1, low); }
                break;
            case StMemoryArea.Shifter:
                Shifter.Write(offset, (ushort)((high << 8) | low));
                Glue.Resolution = Shifter.Resolution;
                Glue.FetchesAhead = Shifter.Scroll != 0;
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
                break;
            case StMemoryArea.Dma:
                Dma.WriteMode((ushort)((high << 8) | low));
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
                }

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

    private BusResponse RegisterResponse(StMemoryArea area) => area switch
    {
        StMemoryArea.Acia or StMemoryArea.Clock => PeripheralResponse,
        StMemoryArea.Mfp or StMemoryArea.Sound => BusResponse.AcknowledgedAfter(ChipWait),
        _ => SlotResponse
    };

    // Waits for the 68000's next slot.
    private BusResponse SlotResponse => BusResponse.AcknowledgedAfter((int)(NextSlot(_clock) - _clock));

    private static ulong NextSlot(ulong clock) => (clock + StGlue.SlotClocks - 1) & ~(StGlue.SlotClocks - 1UL);

    // Waits for the first of E's falls at least ten clocks on.
    private BusResponse PeripheralResponse
    {
        get
        {
            int sinceFall = (int)(_clock % ClocksPerECycle);
            int clocks = sinceFall == 0 ? ClocksPerECycle : (2 * ClocksPerECycle) - sinceFall;
            return BusResponse.Peripheral.Delayed(clocks - ShortestCycle);
        }
    }
}
