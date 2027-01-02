// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu;
using Retrocore.Cpu.M68030;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The logic board of the Macintosh SE/30: main memory, the ROM, two VIAs, the serial, SCSI and disk controllers, the
///  sound chip, the Apple Desktop Bus and the video on the 68030's bus, and the waits that the GLUE gives each.
/// </summary>
/// <remarks>
///  <para>
///   The GLUE decodes physical addresses [1, figure 3-6]. Main memory is from <c>$00000000</c> and the ROM from
///   <c>$40000000</c>, and the memory's banks and the ROM repeat through a gigabyte and a quarter of one. The devices
///   are in the 128K from <c>$50000000</c>, which repeats up to <c>$50FFFFFF</c>: the ROM and the system use them at
///   <c>$50F00000</c>. The video is where slot $E of a Macintosh II is, from <c>$FE000000</c>, with its declaration ROM
///   at the top of each megabyte of it, where the Slot Manager looks for it in 24-bit mode, whose addresses the 68030's
///   memory management unit maps to these, as well as in 32-bit mode. An access to anything else ends in a bus error.
///   From reset until the ROM has VIA 1's PA4 low, the ROM is also where main memory is, and memory isn't reached.
///  </para>
///  <para>
///   Memory has two banks of four SIMMs. VIA 2's PA6 and PA7 tell the GLUE how large the chips of the first are, and
///   with it the address line that selects the second [1, table 4-10]: the ROM finds the size by where memory
///   repeats, and sets them. It stops with an error at 64 MB in one bank, which its table of sizes, at <c>$3A00</c>,
///   has only as two, so that size isn't here.
///  </para>
///  <para>
///   Memory and the ROM answer in four clocks [1], with 32 bits and no burst, which [1] gives only to the IIci and later
///   ones. Memory is refreshed every 15.6 µs for the time of an access [1], which one that comes then waits for. Every
///   device has eight bits. The disk controller, the SCSI controller and the space for expansion answer in four clocks,
///   and so does a write to the sound chip, a read of which takes five [1]. The serial controller has 2.2 µs to
///   recover after each access [1], 35 clocks here. An access of a VIA takes eight, half a microsecond: the GLUE moves
///   the E clock, which the VIAs count at a twentieth of the 68030's, so that the 68030 doesn't wait for it, and keeps
///   its average [1, chapter 4]. Here E stays even, and the access comes between two of its periods.
///  </para>
///  <para>
///   The SCSI controller's data at <c>$6000</c> has each byte wait for the controller's DRQ, and the disks here answer
///   at once. Ten clocks a byte is an estimate from the 1.4 MB a second that [1] gives for such a transfer to memory.
///   An access without DRQ ends in a bus error, after a time that [1] says differs by machine but doesn't give; here
///   it is the Macintosh SE's 265 ms, and 16 µs where nothing answers at all. The video's memory has eight bits and
///   answers in four clocks here: that, and whether it waits for the beam, isn't documented. The devices keep what is
///   read from them out of the 68030's caches, as they must.
///  </para>
///  <para>
///   VIA 1 has the clock and the Apple Desktop Bus as in the Macintosh SE, and the overlay as in the Macintosh Plus.
///   VIA 2 has the interrupts of the video, SCSI and sound, on CA1, CA2, CB1 and CB2 [1, chapter 4]. The SCSI
///   controller's two outputs are taken to go to VIA 2 as they are, asserted high. VIA 2's timer 1 drives its PB7, and that VIA 1's CA1: the vertical blanking
///   interrupt of the system, which the real one only follows by its rate. The GLUE gives VIA 1's interrupt level 1,
///   VIA 2's 2, the serial controller's 4 and the interrupt switch's 7, and the highest goes to the 68030, which takes
///   its autovector [1].
///  </para>
///  <para>
///   The devices run each period of the E clock, 1.28 µs, and when the 68030 uses them, so that an interrupt can be up to
///   that late. Nothing is in the processor-direct slot, and the lines that would come from it are high. An undriven
///   bus reads as 1s.
///  </para>
///  <para>
///   References: [1] <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple, 1990), chapters 3 to 5 and
///   11 to 13.
///  </para>
/// </remarks>
public sealed class MacSe30Bus : IM68030Bus
{
    /// <summary>
    ///  The size of the ROM, in bytes.
    /// </summary>
    public const int RomSize = 0x4_0000;

    /// <summary>
    ///  The size of the video's declaration ROM, in bytes.
    /// </summary>
    public const int VideoRomSize = 0x2000;

    /// <summary>
    ///  The 68030's clocks in a period of the E clock, which the VIAs count.
    /// </summary>
    public const int ClocksPerViaCycle = 20;

    private const ulong SccClock = 3_672_000;

    // The waits beyond the 68030's two clocks.
    private const int OneWait = 2;
    private const int SoundReadWait = 3;
    private const int ViaWait = 6;
    private const int HandshakeWait = 8;
    private const int ShortestCycle = 2;
    private const ulong SccRecovery = 35;
    private const int UnansweredWait = 250;
    private const int ScsiErrorWait = (int)(MacSe30Machine.ClocksPerSecond * 265 / 1000);

    private const ulong RefreshPeriod = 244;
    private const int RefreshClocks = 4;

    // The regions of the address space, by A24-A31.
    private const uint DeviceRegion = 0x50;
    private const uint VideoRegion = 0xFE;
    private const uint VideoRomPart = 0xF;
    private const uint DeviceMask = 0x1_FFFF;
    private const int DeviceShift = 13;
    private const int RegisterShift = 9;
    private const int ScsiRegisterShift = 4;
    private const int ScsiInputData = 6;
    private const uint SccChannelA = 0x02;
    private const uint SccData = 0x04;
    private const uint InterruptSpace = 0xF_0000;
    private const byte Undriven = 0xFF;

    // VIA 1's port A, and port B, which is the Macintosh SE's but for PB6.
    private const byte OverlayOn = 0x10;
    private const byte DriveSelect = 0x20;
    private const byte AlternateScreenOff = 0x40;
    private const byte TransferRequestOff = 0x80;
    private const byte ClockData = 0x01;
    private const byte ClockClock = 0x02;
    private const byte ClockDisable = 0x04;
    private const byte AdbInterruptOff = 0x08;
    private const int AdbStateShift = 4;
    private const byte VideoInterruptOff = 0x40;

    // VIA 2's ports.
    private const byte VideoInterruptLineOff = 0x20;
    private const int ChipSizeShift = 6;
    private const byte CachesOn = 0x01;
    private const byte TiedLow = 0x48;
    private const byte VerticalBlanking = 0x80;
    private const int SmallestBankShift = 20;

    private readonly byte[] _ram;
    private readonly uint _firstBankMask;
    private readonly uint _secondBankMask;
    private readonly byte[] _rom;
    private readonly byte[] _videoRom;
    private readonly List<ScsiHardDiskSlot> _hardDisks = [];
    private readonly CycleClock _viaClock = new();

    // The address line that selects the second bank, as a mask.
    private uint _bankSelect;
    private ulong _clock;
    private ulong _nextCycle = ClocksPerViaCycle;
    private ulong _nextHalfSecond = MacSe30Machine.ClocksPerSecond / 2;
    private bool _secondEnds;
    private uint _output1Version;
    private uint _output2Version;
    private bool _clockLine;
    private bool _clockOutput = true;
    private ulong _sccFree;

    /// <summary>
    ///  Creates the board at power-up, its memory 0.
    /// </summary>
    /// <param name="rom">The ROM, 256K, copied.</param>
    /// <param name="videoRom">The video's declaration ROM, 8K, copied.</param>
    /// <param name="transceiver">The firmware of the Apple Desktop Bus transceiver, 1K, copied.</param>
    /// <param name="ramSize">The size of main memory, in bytes: one of <see cref="RamSizes"/>.</param>
    /// <exception cref="ArgumentException">A ROM isn't its size.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ramSize"/> is another size.</exception>
    public MacSe30Bus(
        ReadOnlySpan<byte> rom,
        ReadOnlySpan<byte> videoRom,
        ReadOnlySpan<byte> transceiver,
        int ramSize)
    {
        if (rom.Length != RomSize) { throw new ArgumentException("The Macintosh SE/30's ROM is 256K.", nameof(rom)); }
        if (videoRom.Length != VideoRomSize)
        {
            throw new ArgumentException("The Macintosh SE/30's video declaration ROM is 8K.", nameof(videoRom));
        }

        if (!RamSizes.Contains(ramSize))
        {
            string sizes = string.Join(", ", RamSizes.Select(size => size >> SmallestBankShift));
            throw new ArgumentOutOfRangeException(
                nameof(ramSize),
                ramSize,
                $"The Macintosh SE/30's memory is {sizes} MB.");
        }

        _rom = rom.ToArray();
        _videoRom = videoRom.ToArray();
        _ram = new byte[ramSize];

        // A bank is 1, 4, 16 or 64 MB, and the first is the larger.
        int first = 1 << SmallestBankShift;
        while (first * 4L <= ramSize) { first *= 4; }
        _firstBankMask = (uint)first - 4;
        _secondBankMask = ramSize > first ? (uint)(ramSize - first) - 4 : 0;

        ScsiBus = new();
        Scsi = new(ScsiBus);
        SetHardDiskCount(1);
        Via1 = new(_viaClock);
        Via2 = new(_viaClock);
        Adb = new(Via1, transceiver);
        Keyboard = new(Via1, Adb.Keyboard);
        Mouse = new(Adb.Mouse);
        Drives = new(
            Swim.Iwm,
            Swim,
            () => _clock,
            (int)MacSe30Machine.ClocksPerSecond,
            SonyDriveKind.SuperDrive,
            hasUpper: false,
            mostHardDisks: 0);

        const string Serial = "RS-422 serial port";
        ModemPort = new(Scc, channelB: false, "serialA", "Modem port", Serial, ModemInputsChanged);
        PrinterPort = new(Scc, channelB: true, "serialB", "Printer port", Serial, ModemInputsChanged);
        Scc.Transmitted = Transmit;
        Scc.SdlcTransmitted = (channelB, unit, value) =>
        {
            if (channelB) { LocalTalk?.Send(unit, value); }
        };

        ModemInputsChanged();
        Reset();
    }

    /// <summary>
    ///  Gets the sizes main memory can have, in bytes.
    /// </summary>
    public static IReadOnlyList<int> RamSizes { get; } =
        [.. ((int[])[1, 2, 4, 5, 8, 16, 32, 128]).Select(size => size << SmallestBankShift)];

    /// <summary>
    ///  Gets main memory, the first bank and then the second.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public MacSe30Video Video { get; } = new();

    /// <summary>
    ///  Gets the first VIA, which interrupts at level 1.
    /// </summary>
    public Via6522 Via1 { get; }

    /// <summary>
    ///  Gets the second VIA, which interrupts at level 2.
    /// </summary>
    public Via6522 Via2 { get; }

    /// <summary>
    ///  Gets the serial controller, which interrupts at level 4: channel A is the modem port, and B the printer port.
    /// </summary>
    public Scc8530 Scc { get; } = new(MacSe30Machine.ClocksPerSecond, SccClock, SccClock, SccClock);

    /// <summary>
    ///  Gets the modem port, on the serial controller's channel A.
    /// </summary>
    public SccSerialPort ModemPort { get; }

    /// <summary>
    ///  Gets the printer port, on the serial controller's channel B.
    /// </summary>
    public SccSerialPort PrinterPort { get; }

    /// <summary>
    ///  Gets the printer on the printer port, or null without one (see <see cref="ConnectPrinter"/>).
    /// </summary>
    public ISerialPrinter? Printer { get; private set; }

    /// <summary>
    ///  Gets the LocalTalk box on the printer port, or null without one (see <see cref="ConnectLocalTalk"/>).
    /// </summary>
    public LocalTalkBox? LocalTalk { get; private set; }

    /// <summary>
    ///  Gets the disk controller.
    /// </summary>
    public Swim Swim { get; } = new();

    /// <summary>
    ///  Gets the disk drives.
    /// </summary>
    public MacDrives Drives { get; }

    /// <summary>
    ///  Gets the real-time clock and its 256 bytes of parameter memory.
    /// </summary>
    public MacRealTimeClock RealTimeClock { get; } = new(isExtended: true);

    /// <summary>
    ///  Gets the SCSI controller.
    /// </summary>
    public Ncr5380 Scsi { get; }

    /// <summary>
    ///  Gets the bus of the SCSI port, for its disks.
    /// </summary>
    public ScsiBus ScsiBus { get; }

    /// <summary>
    ///  Gets the places for hard disks on the SCSI port, by their SCSI IDs from 0 (see
    ///  <see cref="SetHardDiskCount"/>).
    /// </summary>
    public IReadOnlyList<ScsiHardDiskSlot> HardDisks => _hardDisks;

    /// <summary>
    ///  Gets the Apple Desktop Bus transceiver.
    /// </summary>
    public AdbTransceiver Adb { get; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public MacKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the mouse.
    /// </summary>
    public MacMouse Mouse { get; }

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public AppleSoundChip Sound { get; } = new(MacSe30Machine.ClocksPerSecond);

    /// <summary>
    ///  Gets the sound output.
    /// </summary>
    public MacSe30Audio Audio { get; } = new();

    /// <summary>
    ///  Gets whether the ROM is where main memory will be, as from reset until VIA 1's PA4 is driven low.
    /// </summary>
    public bool IsOverlaid { get; private set; }

    /// <summary>
    ///  Gets or sets whether the programmer's interrupt switch is pressed.
    /// </summary>
    public bool InterruptSwitch { get; set; }

    /// <summary>
    ///  Gets the interrupt level the GLUE requests: 7 for the interrupt switch, else 4 for the serial controller, 2 for
    ///  VIA 2 or 1 for VIA 1.
    /// </summary>
    public int InterruptLevel
    {
        get
        {
            if (InterruptSwitch) { return 7; }
            if (Scc.InterruptRequest) { return 4; }
            return Via2.InterruptRequested ? 2 : Via1.InterruptRequested ? 1 : 0;
        }
    }

    /// <summary>
    ///  Gets the clock the devices have run to.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Gets or sets the processor, which has the time of each bus cycle and the input that turns its caches off.
    /// </summary>
    internal M68030Processor<MacSe30Bus>? Processor { get; set; }

    /// <summary>
    ///  Connects a printer to the printer port, whose handshake line is then the printer's DTR.
    /// </summary>
    /// <param name="printer">The printer, whose ticks are <see cref="MacSe30Machine.ClocksPerSecond"/>'s.</param>
    /// <exception cref="InvalidOperationException">There is something on the port already.</exception>
    public void ConnectPrinter(ISerialPrinter printer)
    {
        CheckPrinterPortIsFree();
        PrinterPort.Connect(printer);
        Printer = printer;
    }

    /// <summary>
    ///  Connects the printer port to a LocalTalk cable.
    /// </summary>
    /// <param name="cable">The cable.</param>
    /// <exception cref="InvalidOperationException">There is something on the port already.</exception>
    public void ConnectLocalTalk(ILocalTalkCable cable)
    {
        CheckPrinterPortIsFree();
        LocalTalk = new(Scc, channelB: true, MacSe30Machine.ClocksPerSecond, cable);
    }

    /// <summary>
    ///  Sets how many places for hard disks the SCSI port has: one at first.
    /// </summary>
    /// <param name="count">From 0 to 7, the IDs below the Macintosh's own.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="count"/> is another number.</exception>
    public void SetHardDiskCount(int count)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(count);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, MacBus.MostHardDisks);
        while (_hardDisks.Count > count)
        {
            ScsiBus.Remove(_hardDisks[^1].Drive);
            _hardDisks.RemoveAt(_hardDisks.Count - 1);
        }

        while (_hardDisks.Count < count)
        {
            ScsiHardDiskSlot disk = MacBus.CreateHardDisk(
                _hardDisks.Count,
                MacSe30Machine.ClocksPerSecond,
                () => _clock);

            _hardDisks.Add(disk);
            ScsiBus.Add(disk.Drive);
        }
    }

    /// <summary>
    ///  Resets the devices, as the reset switch and the 68030's <c>RESET</c> instruction do, which puts the overlay on.
    ///  Memory, the video's timing, the clock, the keyboard and the mouse keep on.
    /// </summary>
    public void Reset()
    {
        Via1.Reset();
        Via2.Reset();
        Scc.Reset();
        Swim.Reset();
        Scsi.Reset();
        Adb.Reset();
        Sound.Reset();
        Look();
    }

    /// <summary>
    ///  Runs the devices to a clock.
    /// </summary>
    /// <param name="clock">
    ///  The 68030's clocks since power-up; an earlier one than they have run to changes nothing.
    /// </param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void RunTo(ulong clock)
    {
        if (clock >= _nextCycle) { RunCyclesTo(clock); }
        if (clock > _clock) { _clock = clock; }
    }

    private void RunCyclesTo(ulong clock)
    {
        while (_nextCycle <= clock)
        {
            _clock = _nextCycle;
            _nextCycle += ClocksPerViaCycle;
            _viaClock.Advance();
            RunDevices();
            if (_viaClock.Due) { Look(); }
        }
    }

    // Runs everything but the VIAs, which count by themselves, to the E clock's fall.
    private void RunDevices()
    {
        ulong half = _clock / MacSe30Machine.ClocksPerClassicClock;
        if (half >= Keyboard.NextEvent) { Keyboard.Advance(half); }
        Adb.RunTo(half);
        Video.RunTo(_clock);
        if (!Scc.TryAdvanceWithoutEvent(_clock)) { Scc.RunTo(_clock); }

        LocalTalk?.RunTo(_clock);
        if (!ModemPort.Sender.IsIdle) { ModemPort.Sender.Advance(ClocksPerViaCycle); }
        if (!PrinterPort.Sender.IsIdle) { PrinterPort.Sender.Advance(ClocksPerViaCycle); }
        Printer?.Advance(ClocksPerViaCycle);
        Sound.RunTo(_clock);
        Audio.Tick(Sound);
        if (_clock >= _nextHalfSecond) { EndHalfSecond(); }

        bool slots = !Video.InterruptRequest;
        if (Via2.CA1 != slots) { Via2.CA1 = slots; }
        if (Via2.CB1 == Sound.InterruptRequest) { Via2.CB1 = !Sound.InterruptRequest; }
    }

    private void EndHalfSecond()
    {
        _nextHalfSecond += MacSe30Machine.ClocksPerSecond / 2;
        if (_secondEnds) { RealTimeClock.Tick(); }
        Via1.CA2 = !_secondEnds;
        _secondEnds = !_secondEnds;
    }

    // Takes the VIAs' outputs to what they drive, and finds when they next change by themselves.
    private void Look()
    {
        if (Via2.OutputVersion != _output2Version)
        {
            _output2Version = Via2.OutputVersion;
            byte b = Via2.PortB;
            bool blanking = (b & VerticalBlanking) != 0;
            if (Via1.CA1 != blanking) { Via1.CA1 = blanking; }
            _bankSelect = 1u << (SmallestBankShift + (Via2.PortAOutput >> ChipSizeShift) * 2);
            bool disabled = (b & CachesOn) == 0;
            if (Processor is { } processor && processor.CachesDisabled != disabled)
            {
                processor.CachesDisabled = disabled;
            }
        }

        if (Via1.OutputVersion != _output1Version)
        {
            _output1Version = Via1.OutputVersion;
            TakeOutputs(Via1.PortAOutput, Via1.PortBOutput);
        }

        _viaClock.Rest();
        _viaClock.Wake(Via1.NextEventCycle);
        _viaClock.Wake(Via2.NextEventCycle);
    }

    private void TakeOutputs(byte a, byte b)
    {
        IsOverlaid = (a & OverlayOn) != 0;
        Drives.Select((a & DriveSelect) != 0);
        Video.ShowsAlternateScreen = (a & AlternateScreenOff) == 0;
        Video.InterruptEnabled = (b & VideoInterruptOff) == 0;
        Adb.State = (b >> AdbStateShift) & AdbTransceiver.IdleState;
        RealTimeClock.Enabled = (b & ClockDisable) == 0;
        if (!RealTimeClock.Enabled) { _clockOutput = true; }
        bool clock = (b & ClockClock) != 0;
        if (clock == _clockLine) { return; }
        _clockLine = clock;

        // The clock takes a bit as its clock rises and gives the next as it falls.
        if (clock) { RealTimeClock.ClockIn((b & ClockData) != 0); }
        else { _clockOutput = RealTimeClock.ClockOut(); }
    }

    /// <inheritdoc/>
    public M68030BusResponse Read(uint address, M68030BusAccess access, out uint value)
    {
        if (address < 0x4000_0000 && !IsOverlaid && !access.IsCpuSpace)
        {
            value = TryFindRam(address, out int index) ? ReadLong(_ram, index) : uint.MaxValue;
            return new(OneWait + RefreshWait());
        }

        return ReadOther(address, access, out value);
    }

    private M68030BusResponse ReadOther(uint address, M68030BusAccess access, out uint value)
    {
        value = uint.MaxValue;
        if (access.IsCpuSpace)
        {
            return (address & InterruptSpace) == InterruptSpace ? M68030BusResponse.Autovector : Unanswered;
        }

        MacSe30MemoryArea area = Area(address);
        if (area == MacSe30MemoryArea.Rom)
        {
            value = ReadLong(_rom, (int)address & (RomSize - 4));
            return new(OneWait);
        }

        if (area is MacSe30MemoryArea.VideoRam or MacSe30MemoryArea.VideoRom)
        {
            value = (uint)PeekVideo(address) << 24;
            return new(OneWait, M68030PortSize.Byte);
        }

        if (area == MacSe30MemoryArea.None) { return Unanswered; }
        M68030BusResponse response = BeginAccess(area);
        if (response.Ending == BusEnding.BusError) { return response; }
        byte read = area switch
        {
            MacSe30MemoryArea.Via1 => ReadVia(Via1, address),
            MacSe30MemoryArea.Via2 => ReadVia(Via2, address),
            MacSe30MemoryArea.Scc => (address & SccData) == 0
                ? Scc.ReadControl((address & SccChannelA) == 0)
                : Scc.ReadData((address & SccChannelA) == 0),

            MacSe30MemoryArea.ScsiHandshake or MacSe30MemoryArea.ScsiData => Scsi.ReadDma(),
            MacSe30MemoryArea.Scsi => Scsi.Read(ScsiRegister(address)),
            MacSe30MemoryArea.Sound => Sound.Read(address),
            MacSe30MemoryArea.Swim => Swim.Read(Register(address), _clock),
            _ => Undriven
        };

        EndAccess(area);
        value = (uint)read << 24;
        if (area == MacSe30MemoryArea.Sound) { response = response with { WaitClocks = SoundReadWait }; }
        return response with { IsCacheInhibited = true };
    }

    /// <inheritdoc/>
    public M68030BusResponse Write(uint address, M68030BusAccess access, uint value)
    {
        if (address < 0x4000_0000 && !access.IsCpuSpace)
        {
            if (!IsOverlaid && TryFindRam(address, out int index)) { WriteRam(index, address & 3, access.Size, value); }
            return new(OneWait + RefreshWait());
        }

        if (access.IsCpuSpace) { return Unanswered; }
        byte written = (byte)(value >> 24);
        MacSe30MemoryArea area = Area(address);
        switch (area)
        {
            case MacSe30MemoryArea.None:
                return Unanswered;
            case MacSe30MemoryArea.Rom:
                return new(OneWait);
            case MacSe30MemoryArea.VideoRam:
                Video.Ram[(int)(address & (MacSe30Video.MemorySize - 1))] = written;
                return new(OneWait, M68030PortSize.Byte);
            case MacSe30MemoryArea.VideoRom:
                return new(OneWait, M68030PortSize.Byte);
        }

        M68030BusResponse response = BeginAccess(area);
        if (response.Ending == BusEnding.BusError) { return response; }
        switch (area)
        {
            case MacSe30MemoryArea.Via1:
                WriteVia(Via1, address, written);
                break;
            case MacSe30MemoryArea.Via2:
                WriteVia(Via2, address, written);
                break;
            case MacSe30MemoryArea.Scc when (address & SccData) == 0:
                Scc.WriteControl((address & SccChannelA) == 0, written);
                break;
            case MacSe30MemoryArea.Scc:
                Scc.WriteData((address & SccChannelA) == 0, written);
                break;
            case MacSe30MemoryArea.ScsiHandshake or MacSe30MemoryArea.ScsiData:
                Scsi.WriteDma(written);
                break;
            case MacSe30MemoryArea.Scsi:
                Scsi.Write(ScsiRegister(address), written);
                break;
            case MacSe30MemoryArea.Sound:
                Sound.Write(address, written);
                break;
            case MacSe30MemoryArea.Swim:
                Swim.Write(Register(address), written, _clock);
                break;
        }

        EndAccess(area);
        return response;
    }

    /// <summary>
    ///  Gets what answers a physical address now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public MacSe30MemoryArea Area(uint address)
    {
        uint region = address >> 24;
        if (region < 0x40) { return IsOverlaid ? MacSe30MemoryArea.Rom : MacSe30MemoryArea.Ram; }
        if (region < DeviceRegion) { return MacSe30MemoryArea.Rom; }
        if (region == VideoRegion)
        {
            return ((address >> 16) & VideoRomPart) == VideoRomPart
                ? MacSe30MemoryArea.VideoRom
                : MacSe30MemoryArea.VideoRam;
        }

        return region != DeviceRegion ? MacSe30MemoryArea.None : ((address & DeviceMask) >> DeviceShift) switch
        {
            0 => MacSe30MemoryArea.Via1,
            1 => MacSe30MemoryArea.Via2,
            2 => MacSe30MemoryArea.Scc,
            3 => MacSe30MemoryArea.ScsiHandshake,
            < 8 => MacSe30MemoryArea.None,
            8 => MacSe30MemoryArea.Scsi,
            9 => MacSe30MemoryArea.ScsiData,
            10 => MacSe30MemoryArea.Sound,
            11 => MacSe30MemoryArea.Swim,
            _ => MacSe30MemoryArea.Expansion
        };
    }

    /// <summary>
    ///  Reads the byte at a physical address, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>
    ///  The byte; <c>$FF</c> for the serial and disk controllers, whose reads change them, and where nothing answers.
    /// </returns>
    public byte Peek(uint address) => Area(address) switch
    {
        MacSe30MemoryArea.Ram => TryFindRam(address, out int index) ? _ram[index | (int)(address & 3)] : Undriven,
        MacSe30MemoryArea.Rom => _rom[address & (RomSize - 1)],
        MacSe30MemoryArea.VideoRam or MacSe30MemoryArea.VideoRom => PeekVideo(address),
        MacSe30MemoryArea.Via1 => Via1.Peek((byte)Register(address), PortA1, PortB1),
        MacSe30MemoryArea.Via2 => Via2.Peek((byte)Register(address), PortA2, PortB2),
        MacSe30MemoryArea.Scsi => Scsi.Peek(ScsiRegister(address)),
        MacSe30MemoryArea.ScsiHandshake or MacSe30MemoryArea.ScsiData => Scsi.Peek(ScsiInputData),
        MacSe30MemoryArea.Sound => Sound.Peek(address),
        _ => Undriven
    };

    /// <summary>
    ///  Writes a byte of main memory or the video's, for a debugger.
    /// </summary>
    /// <param name="address">The physical address.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether either memory answers the address.</returns>
    public bool TryPoke(uint address, byte value)
    {
        switch (Area(address))
        {
            case MacSe30MemoryArea.Ram when TryFindRam(address, out int index):
                _ram[index | (int)(address & 3)] = value;
                return true;
            case MacSe30MemoryArea.VideoRam:
                Video.Ram[(int)(address & (MacSe30Video.MemorySize - 1))] = value;
                return true;
            default:
                return false;
        }
    }

    private void CheckPrinterPortIsFree()
    {
        if (Printer is not null) { throw new InvalidOperationException("The printer port has a printer."); }
        if (LocalTalk is not null) { throw new InvalidOperationException("The printer port has a LocalTalk box."); }
    }

    private static M68030BusResponse Unanswered => new(UnansweredWait, M68030PortSize.Long, BusEnding.BusError);

    private static uint ReadLong(byte[] memory, int index) =>
        BinaryPrimitives.ReadUInt32BigEndian(memory.AsSpan(index, 4));

    // Where the longword of an address is in _ram, or false in an empty bank.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private bool TryFindRam(uint address, out int index)
    {
        if ((address & _bankSelect) == 0)
        {
            index = (int)(address & _firstBankMask);
            return true;
        }

        index = (int)(address & _secondBankMask) + (int)_firstBankMask + 4;
        return _secondBankMask != 0;
    }

    private void WriteRam(int index, uint lane, int size, uint value)
    {
        if (size == 4 && lane == 0)
        {
            BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan(index, 4), value);
            return;
        }

        int end = Math.Min((int)lane + size, 4);
        for (int i = (int)lane; i < end; i++) { _ram[index + i] = (byte)(value >> (24 - (i * 8))); }
    }

    // The clocks an access of main memory waits for the refresh that is under way.
    private int RefreshWait()
    {
        int phase = (int)((Processor?.Clocks ?? _clock) % RefreshPeriod);
        return phase < RefreshClocks ? RefreshClocks - phase : 0;
    }

    private byte PeekVideo(uint address) => ((address >> 16) & VideoRomPart) == VideoRomPart
        ? _videoRom[address & (VideoRomSize - 1)]
        : Video.Ram[(int)(address & (MacSe30Video.MemorySize - 1))];

    // Runs the devices to the time of an access to one, and gives what the cycle waits.
    private M68030BusResponse BeginAccess(MacSe30MemoryArea area)
    {
        RunTo(Processor?.Clocks ?? _clock);
        int wait = OneWait;
        switch (area)
        {
            case MacSe30MemoryArea.Via1 or MacSe30MemoryArea.Via2:
                wait = ViaWait;
                break;
            case MacSe30MemoryArea.Scc:
                if (_sccFree > _clock) { wait += (int)(_sccFree - _clock); }
                _sccFree = _clock + (ulong)(wait + ShortestCycle) + SccRecovery;
                break;
            case MacSe30MemoryArea.ScsiHandshake when Scsi.DmaRequest:
                wait = HandshakeWait;
                break;
            case MacSe30MemoryArea.ScsiHandshake:
                return new(ScsiErrorWait, M68030PortSize.Long, BusEnding.BusError);
        }

        return new(wait, M68030PortSize.Byte);
    }

    // Takes what an access changed to what it drives.
    private void EndAccess(MacSe30MemoryArea area)
    {
        switch (area)
        {
            case MacSe30MemoryArea.Scsi or MacSe30MemoryArea.ScsiData or MacSe30MemoryArea.ScsiHandshake:
                // DRQ goes off with each byte that moves, also where the disk has the next one at once.
                if (area != MacSe30MemoryArea.Scsi && Via2.CA2) { Via2.CA2 = false; }
                if (Via2.CA2 != Scsi.DmaRequest) { Via2.CA2 = Scsi.DmaRequest; }
                if (Via2.CB2 != Scsi.InterruptRequest) { Via2.CB2 = Scsi.InterruptRequest; }
                break;
            case MacSe30MemoryArea.Sound:
                if (Via2.CB1 == Sound.InterruptRequest) { Via2.CB1 = !Sound.InterruptRequest; }
                break;
        }

        if (_viaClock.Due) { Look(); }
    }

    private byte ReadVia(Via6522 via, uint address)
    {
        SetInputs(via);
        return via.Read((byte)Register(address));
    }

    private void WriteVia(Via6522 via, uint address, byte value)
    {
        SetInputs(via);
        via.Write((byte)Register(address), value);
    }

    private void SetInputs(Via6522 via)
    {
        bool isFirst = via == Via1;
        via.PortAInput = isFirst ? PortA1 : PortA2;
        via.PortBInput = isFirst ? PortB1 : PortB2;
    }

    // What drives the VIAs' ports; what nothing does reads as 1.
    private byte PortA1 => (byte)(Scc.Requests(channelB: false) || Scc.Requests(channelB: true)
        ? 0xFF & ~TransferRequestOff
        : 0xFF);

    private byte PortB1 =>
        (byte)~((_clockOutput ? 0 : ClockData) | (Adb.InterruptRequested ? AdbInterruptOff : 0));

    private byte PortA2 => (byte)(Video.InterruptRequest ? 0xFF & ~VideoInterruptLineOff : 0xFF);

    private static byte PortB2 => 0xFF & ~TiedLow;

    // The registers of the VIAs and the disk controller are on A9-A12, and the SCSI controller's on A4-A6.
    private static int Register(uint address) => (int)(address >> RegisterShift) & 0xF;

    private static int ScsiRegister(uint address) => (int)(address >> ScsiRegisterShift) & 7;

    // Sends a character that the serial controller has transmitted from its port, if RTS has the line driver on.
    private void Transmit(bool channelB, byte value)
    {
        SccSerialPort port = channelB ? PrinterPort : ModemPort;
        if (port.RequestToSend) { port.Send(value); }
    }

    // The ports' handshake inputs, as on the other Macintoshes (see MacBus): CTS is on while the far end isn't ready.
    private void ModemInputsChanged()
    {
        bool isModemHeld = ModemPort is not null && !ModemPort.FarEndReady;
        bool isPrinterHeld = PrinterPort is not null && !PrinterPort.FarEndReady;
        Scc.SetModemInputs(channelB: false, carrierDetect: false, clearToSend: isModemHeld);
        Scc.SetModemInputs(channelB: true, carrierDetect: false, clearToSend: isPrinterHeld);
    }
}
