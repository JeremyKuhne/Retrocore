// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;
using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The logic board of the Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic: main memory, the ROM,
///  the VIA, the serial controller, the disk controller and the clock on the 68000's bus, with the Plus's and the later
///  ones' SCSI controller, and the waits the board's PALs or gate array give each.
/// </summary>
/// <remarks>
///  <para>
///   The PALs decode A21-A23 [1] [2]: with the overlay off, main memory from <c>$000000</c>, the ROM from
///   <c>$400000</c>, the serial controller from <c>$800000</c>, the disk controller from <c>$C00000</c>, and the VIA
///   and the clock phase bit from <c>$E00000</c>. At reset the VIA's PA4 (vOverlay) floats high, which puts the ROM
///   from <c>$000000</c> and main memory from <c>$600000</c> until the ROM drives it low. Each repeats through its
///   block: the ROM's chips are also enabled only while A20 is low, and so is the VIA; and the phase bit is driven on
///   D0 while A19 is low.
///  </para>
///  <para>
///   Every cycle ends, with DTACK below <c>$E00000</c> and with VPA above, and none in a bus error [3]. When it ends
///   follows memory's slots of four clocks [2]: main memory's at the end of the first slot, at least four clocks after
///   the cycle starts, that neither the screen nor the sound has (see <see cref="MacVideo"/>); the ROM's, the disk
///   controller's and an undecoded address's at the end of the first slot of any kind; and the serial controller's at
///   the end of every other slot, at least five clocks on. So a program runs faster in the ROM than in memory. The
///   68000 ends a VPA cycle itself, in time with its E clock, a tenth of its own and the VIA's: with the first of E's
///   falls at least ten clocks after the cycle starts, so in 10 to 19 clocks [5]. Where E's falls are from power-up
///   isn't documented; here one is at clock 0.
///  </para>
///  <para>
///   The Plus's board [6] has the same PALs but for BMU2 in place of BMU0, and another, CAS, that selects its memory in
///   sockets, the ROM and the SCSI controller. Its map differs from <c>$400000</c> to <c>$7FFFFF</c>. Its 128K ROM is
///   there only below <c>$500000</c> whether the overlay is on or off, and where A17, which is the chips' output
///   enable, is 0: from the ROM not repeating at <c>$420000</c>, the ROM knows that the board has SCSI and the larger
///   clock [7]. The SCSI controller is from <c>$580000</c>, whose cycles are taken here to end as the ROM's do. Its
///   registers are on A4-A6, and A9 selects it by DACK, for a byte of a DMA transfer. The program paces the transfer,
///   as the controller's interrupt and DMA request pins aren't connected [6]. The controller's read strobe is UDS and
///   its write strobe LDS, whether the 68000 reads or writes, so a program reads at even addresses and writes at odd
///   ones; here the other strobe does nothing, where on the board a write at an even address reads the chip. Memory of
///   1, 2 or 4 MB repeats through its 4 MB. With 2.5 MB, two sockets have 1 MB each, the first 2 MB, and the other two
///   256 KB each, which repeat through the rest [6].
///  </para>
///  <para>
///   The Macintosh SE has a gate array in place of the PALs [8]. It decodes A20-A23: main memory from <c>$000000</c>,
///   the ROM from <c>$400000</c>, the SCSI controller from <c>$580000</c>, the serial controller's reads from
///   <c>$900000</c> and writes from <c>$B00000</c>, the disk controller from <c>$D00000</c> and the VIA from
///   <c>$E80000</c>. From reset the ROM is from <c>$000000</c> too, for reads, and memory from <c>$600000</c>, 1 or 2
///   MB from its start but 2.5 or 4 from its third megabyte, until the first access from <c>$400000</c> to
///   <c>$5FFFFF</c>, which already sees the map without the overlay. Its times are in periods of the 15.6672 MHz clock,
///   two to one of the 68000's: DTACK comes every four, so the 68000 never waits in the ROM; for memory every eight,
///   but for the slots of the screen, which reads two words in one, and the sound; and for the serial controller eight
///   later than others, and not within 36 of the end of its last access. A DMA access of the SCSI controller has no
///   DTACK until its DRQ is asserted, and if that doesn't come in 265 ms, the cycle ends in a bus error. The disks here
///   answer at once, so an access that finds DRQ off takes the 265 ms and the error without looking again.
///  </para>
///  <para>
///   Its VIA has the Apple Desktop Bus where the other boards' has the mouse: the transceiver's state on PB4 and PB5
///   and its interrupt on PB3 (<see cref="AdbTransceiver"/>). PB6 is an output that, while low, lets the SCSI
///   controller's interrupt request level 1 too, and PA4 low gives the internal drive's enable to the upper one of two
///   [8]. The IWM runs at 15.6672 MHz, twice its rate on the others [3, figure 9-6]. PA3 low, by [8], or
///   high, by [3, chapter 4], clocks the modem port from its connector's new input; nothing is connected to that here.
///  </para>
///  <para>
///   The Macintosh Classic's board is the SE's design with a SWIM, one 1.4 MB drive inside, the line that set the 400K
///   drive's speed going to the screen's brightness, and neither the slot nor the serial port's GPi input [9]. Some of
///   its VIA's signals are "slightly changed", which is all that [9] says of them. PA3, which has no GPi input to work,
///   reads 0 when it is an input, by which the ROM tells the board from the SE FDHD's, whose PA3 reads 1. PA4 selects
///   no drive: the ROM's screen driver sets and clears it with the one drive working, for what isn't documented.
///  </para>
///  <para>
///   The serial controller and the VIA are on the high half of the bus, the disk controller on the low half [1]. The
///   serial controller's read strobe is the decode of <c>$800000</c>-<c>$9FFFFF</c> and its write strobe is LDS [2], so
///   a word access in its read half gives it both, which resets it [4]. The board's clock changes phase on such an
///   access, which the ROM uses to put it in step with the 68000's when the phase bit says it isn't [3]; the clocks
///   are always in step here, and the phase bit reads 0.
///  </para>
///  <para>
///   An undriven bus reads as 1s here, as does the clock's data line while the clock is disabled; what they read as on
///   the board isn't documented. The clock's one-second line, the VIA's CA2, falls as the second is counted and rises
///   half a second later; the documents give only the second's length. The 68000's <c>RESET</c> instruction pulls the
///   chips' reset line, as the reset switch does (see <see cref="Reset"/>).
///  </para>
///  <para>
///   References: [1] schematic 050-0073-C (Apple, 1983); [2] the equations of the board's PALs, decoded from the fuse
///   maps of a 1983 prototype and run as the schematic wires them (the plans repository's
///   <c>docs/macintosh/pals/sim</c>); [3] <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple,
///   1990), chapter 3; [4] <em>Z8030/Z8530 SCC Technical Manual</em> (Zilog, 1986), the pin descriptions; [5]
///   <em>M68000 Microprocessors User's Manual</em>, revision 8 (Motorola, 1993), appendix B; [6] schematic 050-0159-A
///   (Apple); [7] Macintosh Technical Note 37 (Apple, June 1986); [8] <em>Freeport Prototype Developer Manual</em>
///   (Apple, July 1986 and after), the logic board's description and address decodes, and [3], chapters 4 and 9 too;
///   and <em>Inside Macintosh</em>, "The Macintosh Hardware", second draft (Apple, February 1985), for the VIA's lines;
///   [9] <em>Macintosh Classic Developer Note</em> (Apple), chapter 1.
///  </para>
/// </remarks>
public sealed class MacBus : ISignaledBus<uint, ushort, M68000BusAccess>
{
    /// <summary>
    ///  The most hard disks on the SCSI port, whose Macintosh has the last of the bus's eight IDs itself.
    /// </summary>
    public const int MostHardDisks = 7;

    /// <summary>
    ///  The 68000 clocks in a cycle of the E clock, which the VIA counts.
    /// </summary>
    public const int ClocksPerViaCycle = 10;

    // The rate of PCLK and both RTxC.
    private const ulong SccClock = 3_672_000;

    // Two slots, the second of which ends the serial controller's cycle, which takes at least five clocks.
    private const int SccSlotClocks = 2 * MacVideo.SlotClocks;
    private const int SccShortestCycle = 5;
    private const int ShortestCycle = 4;

    private const uint AddressMask = 0xFF_FFFF;
    private const uint A17 = 1 << 17;
    private const uint A19 = 1 << 19;
    private const uint A20 = 1 << 20;
    private const uint A21 = 1 << 21;
    private const uint SccChannelA = 0x02;
    private const uint SccData = 0x04;
    private const int RegisterShift = 9;
    private const uint ScsiAcknowledge = 1 << 9;
    private const int ScsiRegisterShift = 4;
    private const int ScsiInputData = 6;
    private const int TwoMegabytes = 0x20_0000;
    private const int HalfMegabyte = 0x8_0000;
    private const ushort Undriven = 0xFFFF;

    // The Macintosh SE's, in the 68000's clocks, with its addresses in blocks of 1 MB.
    private const int SeSlotClocks = 2;
    private const int SeSccDelay = 4;
    private const ulong SeSccRecovery = 18;
    private const ulong BusErrorClocks = MacintoshMachine.ClocksPerSecond * 265 / 1000;
    private const int MegabyteShift = 20;

    // The VIA's port A.
    private const byte VolumeMask = 0x07;
    private const byte AlternateSoundOff = 0x08;
    private const byte IsNotClassic = 0x08;
    private const byte OverlayOn = 0x10;
    private const byte DriveSelect = 0x20;
    private const byte AlternateScreenOff = 0x40;

    // The VIA's port B.
    private const byte ClockData = 0x01;
    private const byte ClockClock = 0x02;
    private const byte ClockDisable = 0x04;
    private const byte MouseButton = 0x08;
    private const byte MouseX2 = 0x10;
    private const byte MouseY2 = 0x20;
    private const byte HorizontalBlank = 0x40;
    private const byte SoundOff = 0x80;

    // The same pins on the Macintosh SE.
    private const byte LowerDrive = 0x10;
    private const byte AdbInterruptOff = 0x08;
    private const int AdbStateShift = 4;
    private const byte ScsiInterruptOff = 0x40;

    private readonly byte[] _ram;
    private readonly int _ramMask;
    private readonly byte[] _rom;
    private readonly bool _isPlus;
    private readonly bool _isSE;
    private readonly bool _isClassic;
    private readonly List<ScsiHardDiskSlot> _hardDisks = [];
    private readonly CycleClock _viaClock = new();
    private ulong _clock;
    private ulong _nextOther;
    private bool _verticalSync;
    private ulong _nextVia = ClocksPerViaCycle;
    private ulong _nextHalfSecond = MacintoshMachine.ClocksPerSecond / 2;
    private bool _secondEnds;
    private uint _outputVersion;
    private uint _outputs;
    private int _volume;
    private bool _soundOn;
    private bool _clockLine;
    private bool _clockOutput = true;
    private bool _scsiInterrupts;
    private ulong _sccFree;

    /// <summary>
    ///  Creates the board at power-up, its memory 0.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">Its ROM, high byte first, copied.</param>
    /// <param name="ramSize">The size of main memory, in bytes, or null for the model's own.</param>
    /// <param name="transceiver">
    ///  The firmware of the Macintosh SE's Apple Desktop Bus transceiver, 1K, copied; empty for the others.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="rom"/> is not the model's size, or <paramref name="transceiver"/> is not its firmware.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">The model doesn't take <paramref name="ramSize"/>.</exception>
    public MacBus(
        MacModel model,
        ReadOnlySpan<byte> rom,
        int? ramSize = null,
        ReadOnlySpan<byte> transceiver = default)
    {
        ArgumentNullException.ThrowIfNull(model);
        if (rom.Length != model.RomSize)
        {
            throw new ArgumentException($"The {model.Name}'s ROM is {model.RomSize / 1024}K.", nameof(rom));
        }

        int memory = ramSize ?? model.RamSize;
        if (!model.RamSizes.Contains(memory))
        {
            string sizes = string.Join(", ", model.RamSizes.Select(size => $"{size / 1024}K"));
            throw new ArgumentOutOfRangeException(nameof(ramSize), memory, $"The {model.Name}'s memory is {sizes}.");
        }

        _isPlus = model.HasScsi;
        _isSE = model.IsSE;
        _isClassic = model.IsClassic;
        _rom = rom.ToArray();
        _ram = new byte[memory];
        _ramMask = (int)BitOperations.RoundUpToPowerOf2((uint)memory) - 2;
        RealTimeClock = new(model.HasExtendedClock);
        if (model.HasScsi)
        {
            ScsiBus = new();
            Scsi = new(ScsiBus);
            SetHardDiskCount(1);
        }

        Video = new MacVideo(_ram, _isSE, _isClassic);
        Via = new Via6522(_viaClock);
        if (_isSE)
        {
            Adb = new(Via, transceiver);
            Keyboard = new(Via, Adb.Keyboard);
        }
        else { Keyboard = new(Via, model.HasBuiltInKeypad); }

        Mouse = new(Adb?.Mouse);
        int iwmRate = (int)MacintoshMachine.ClocksPerSecond * (_isSE ? 2 : 1);
        int mostHardDisks = _isSE ? 2 : model.RamSize > MacModel.Mac128K.RamSize ? 4 : 0;
        Swim = model.HasSuperDrives ? new() : null;
        Iwm = Swim?.Iwm ?? new();
        SonyDriveKind drives = model.HasSuperDrives
            ? SonyDriveKind.SuperDrive
            : model.HasDoubleSidedDrives ? SonyDriveKind.DoubleSided : SonyDriveKind.SingleSided;

        Drives = new(Iwm, Swim, () => IwmClock, iwmRate, drives, hasUpper: _isSE && !_isClassic, mostHardDisks);
        const string Serial = "RS-422 serial port";
        ModemPort = new(Scc, channelB: false, "serialA", "Modem port", Serial, ModemInputsChanged);
        PrinterPort = new(Scc, channelB: true, "serialB", "Printer port", Serial, ModemInputsChanged);
        Scc.Transmitted = Transmit;
        Scc.SdlcTransmitted = (channelB, unit, value) =>
        {
            if (channelB) { LocalTalk?.Send(unit, value); }
        };

        if (!_isSE)
        {
            Via.CB1 = true;
            Via.CB2 = true;
        }

        ModemInputsChanged();
        Reset();
    }

    /// <summary>
    ///  Gets main memory.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the ROM, high byte first.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the video, whose reads of memory hold up the 68000's.
    /// </summary>
    public MacVideo Video { get; }

    /// <summary>
    ///  Gets the VIA, which interrupts at level 1.
    /// </summary>
    public Via6522 Via { get; }

    /// <summary>
    ///  Gets the serial controller, which interrupts at level 2: channel A is the modem port, and B the printer port.
    /// </summary>
    public Scc8530 Scc { get; } = new(MacintoshMachine.ClocksPerSecond, SccClock, SccClock, SccClock);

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
    ///  Connects a printer to the printer port, whose handshake line is then the printer's DTR.
    /// </summary>
    /// <param name="printer">
    ///  The printer, whose ticks are <see cref="MacintoshMachine.ClocksPerSecond"/>'s. Apple's software is for an
    ///  <see cref="ImageWriter"/>.
    /// </param>
    /// <exception cref="InvalidOperationException">There is something on the port already.</exception>
    public void ConnectPrinter(ISerialPrinter printer)
    {
        CheckPrinterPortIsFree();
        PrinterPort.Connect(printer);
        Printer = printer;
    }

    /// <summary>
    ///  Gets the LocalTalk box on the printer port, or null without one (see <see cref="ConnectLocalTalk"/>).
    /// </summary>
    public LocalTalkBox? LocalTalk { get; private set; }

    /// <summary>
    ///  Connects the printer port to a LocalTalk cable.
    /// </summary>
    /// <param name="cable">The cable.</param>
    /// <exception cref="InvalidOperationException">There is something on the port already.</exception>
    public void ConnectLocalTalk(ILocalTalkCable cable)
    {
        CheckPrinterPortIsFree();
        LocalTalk = new(Scc, channelB: true, MacintoshMachine.ClocksPerSecond, cable);
    }

    private void CheckPrinterPortIsFree()
    {
        if (Printer is not null) { throw new InvalidOperationException("The printer port has a printer."); }
        if (LocalTalk is not null) { throw new InvalidOperationException("The printer port has a LocalTalk box."); }
    }

    /// <summary>
    ///  Gets the disk controller, which on the Macintosh SE FDHD and Classic is the IWM half of the
    ///  <see cref="Swim"/>.
    /// </summary>
    public Iwm Iwm { get; }

    /// <summary>
    ///  Gets the Macintosh SE FDHD's and Classic's disk controller, or null on the others.
    /// </summary>
    public Swim? Swim { get; }

    /// <summary>
    ///  Gets the disk drives.
    /// </summary>
    public MacDrives Drives { get; }

    /// <summary>
    ///  Gets the real-time clock and its parameter memory: 20 bytes on those with a 64K ROM, or 256.
    /// </summary>
    public MacRealTimeClock RealTimeClock { get; }

    /// <summary>
    ///  Gets the SCSI controller of the Macintosh Plus, where its interrupt and DMA request pins aren't connected, or
    ///  of the Macintosh SE, where they are; null on the others.
    /// </summary>
    public Ncr5380? Scsi { get; }

    /// <summary>
    ///  Gets the bus of the SCSI port, for its disks, or null on a Macintosh without one.
    /// </summary>
    public ScsiBus? ScsiBus { get; }

    /// <summary>
    ///  Gets the places for hard disks on the SCSI port, by their SCSI IDs from 0 (see
    ///  <see cref="SetHardDiskCount"/>).
    /// </summary>
    public IReadOnlyList<ScsiHardDiskSlot> HardDisks => _hardDisks;

    /// <summary>
    ///  Gets the device id of a place for a hard disk.
    /// </summary>
    /// <param name="id">The SCSI ID.</param>
    /// <returns>The device id, such as <c>scsi0</c>.</returns>
    public static string HardDiskId(int id) => $"scsi{id}";

    /// <summary>
    ///  Gets the Macintosh SE's Apple Desktop Bus transceiver, on the VIA's CB1 and CB2, or null.
    /// </summary>
    public AdbTransceiver? Adb { get; }

    /// <summary>
    ///  Gets the keyboard, on the VIA's CB1 and CB2, or on the Macintosh SE's Apple Desktop Bus.
    /// </summary>
    public MacKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the mouse, on the serial controller's DCD inputs and the VIA's PB3-PB5, or on the Macintosh SE's Apple
    ///  Desktop Bus.
    /// </summary>
    public MacMouse Mouse { get; }

    /// <summary>
    ///  Gets the sound output.
    /// </summary>
    public MacAudio Audio { get; } = new();

    /// <summary>
    ///  Gets whether the ROM is at <c>$000000</c> and main memory at <c>$600000</c>, as they are from reset until the
    ///  VIA's PA4 is driven low, or on the Macintosh SE until <c>$400000</c> to <c>$5FFFFF</c> is used.
    /// </summary>
    public bool IsOverlaid { get; private set; }

    /// <summary>
    ///  Gets or sets whether the programmer's interrupt switch is pressed.
    /// </summary>
    public bool InterruptSwitch { get; set; }

    /// <summary>
    ///  Gets the interrupt level the board requests: 4 for the interrupt switch, plus 2 for the serial controller or,
    ///  without it, 1 for the VIA or the Macintosh SE's SCSI controller. All are autovectored.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   IPL0 is the VIA's request only while the serial controller has none (the TSG PAL). Level 3, which the Guide's
    ///   table 3-1 says can appear only very briefly before it reverts to level 2, isn't modeled.
    ///  </para>
    /// </remarks>
    public int InterruptLevel =>
        (InterruptSwitch ? 4 : 0) | (Scc.InterruptRequest ? 2 : Via.InterruptRequested || ScsiInterrupts ? 1 : 0);

    /// <summary>
    ///  Gets the clock that a change of <see cref="InterruptLevel"/>, found once the board has run to the end of a step, is
    ///  taken to be from: the last of E's falls for the VIA's timers and shift register, the vertical sync's edge or the
    ///  serial controller's last event if the step had one, and otherwise the step's end.
    /// </summary>
    /// <param name="start">The clock the step started at.</param>
    /// <returns>The clock.</returns>
    internal ulong InterruptClock(ulong start)
    {
        if (InterruptSwitch) { return _clock; }
        ulong clock = _clock;
        if (Scc.InterruptRequest) { clock = Scc.LastEvent; }
        else if (Via.PinInterruptRequested) { clock = Video.LastSyncEdge; }
        else if (Via.InterruptRequested && !ScsiInterrupts) { clock -= clock % ClocksPerViaCycle; }

        return clock > start ? clock : _clock;
    }

    private ulong IwmClock => _isSE ? 2 * _clock : _clock;

    private bool ScsiInterrupts => _scsiInterrupts && Scsi is { InterruptRequest: true };

    /// <summary>
    ///  Gets the clocks that the last bus cycle was held beyond what its response says: the time to the Macintosh
    ///  SE's bus error. The 68000's count of clocks doesn't have them.
    /// </summary>
    internal ulong HeldClocks { get; private set; }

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
        HeldClocks = 0;
    }

    /// <summary>
    ///  Sets how many places for hard disks the SCSI port has: one at first, on a Macintosh with the port.
    /// </summary>
    /// <param name="count">From 0 to 7, the IDs below the Macintosh's own; 0 on a Macintosh without the port.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="count"/> is another number.</exception>
    public void SetHardDiskCount(int count)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(count);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, ScsiBus is null ? 0 : MostHardDisks);
        while (_hardDisks.Count > count)
        {
            ScsiBus?.Remove(_hardDisks[^1].Drive);
            _hardDisks.RemoveAt(_hardDisks.Count - 1);
        }

        while (_hardDisks.Count < count)
        {
            ScsiHardDiskSlot disk = CreateHardDisk(_hardDisks.Count, MacintoshMachine.ClocksPerSecond, () => _clock);
            _hardDisks.Add(disk);
            ScsiBus?.Add(disk.Drive);
        }
    }

    /// <summary>
    ///  Creates a place for a hard disk on a Macintosh's SCSI port.
    /// </summary>
    /// <param name="id">The SCSI ID.</param>
    /// <param name="clocksPerSecond">The rate of <paramref name="now"/>'s clock.</param>
    /// <param name="now">Gets the machine's clock.</param>
    /// <returns>The place.</returns>
    internal static ScsiHardDiskSlot CreateHardDisk(int id, ulong clocksPerSecond, Func<ulong> now) => new(
        id,
        HardDiskId(id),
        $"SCSI disk {id}",
        $"Hard disk with SCSI ID {id}",
        "NCR 5380 on the logic board",
        "For Apple's HD SC Setup to initialize, as the size of Apple's Hard Disk 20SC",
        clocksPerSecond,
        now);

    /// <summary>
    ///  Resets the VIA, the serial, disk and SCSI controllers and the Apple Desktop Bus transceiver, as the reset
    ///  switch and the 68000's <c>RESET</c> instruction do. Memory, the video's timing, the clock, the keyboard and the mouse keep on.
    /// </summary>
    public void Reset()
    {
        Via.Reset();
        Scc.Reset();
        if (Swim is not null) { Swim.Reset(); }
        else { Iwm.Reset(); }

        Scsi?.Reset();
        Adb?.Reset();
        if (_isSE) { IsOverlaid = true; }
        OutputsChanged();
    }

    /// <summary>
    ///  Runs the video, the sound, the VIA, the keyboard, the mouse, the serial controller and the clock's seconds to a
    ///  clock.
    /// </summary>
    /// <param name="clock">
    ///  The 68000 clocks since power-up. A call that runs past a whole vertical sync doesn't show it to the VIA.
    /// </param>
    public void RunTo(ulong clock)
    {
        RunViaTo(clock);
        // Keyboard and mouse input can arrive between steps, as can serial input, so check those live.
        if (!_isSE
            && clock < _nextOther
            && clock >= _clock
            && clock < Keyboard.NextEvent
            && clock < Mouse.NextEvent
            && Via.CA1 == _verticalSync
            && LocalTalk is null
            && Printer is null
            && ModemPort.Sender.IsIdle
            && PrinterPort.Sender.IsIdle
            && Scc.TryAdvanceWithoutEvent(clock))
        {
            Video.AdvanceClock(clock);
        }
        else
        {
            RunOtherTo(clock);
        }

        _clock = clock;
    }

    private void RunOtherTo(ulong clock)
    {
        if (clock >= Keyboard.NextEvent)
        {
            Keyboard.Advance(clock);
            if (Via.OutputVersion != _outputVersion) { OutputsChanged(); }
        }

        Adb?.RunTo(clock);
        Video.RunTo(clock);
        ulong nextVideo = 0;
        bool sync = _isSE ? Video.VerticalSync : Video.VerticalSyncAndNextEvent(out nextVideo);
        if (sync != Via.CA1) { Via.CA1 = sync; }

        while (_nextHalfSecond <= clock)
        {
            // Two halves make a second whose clocks, 7,833,600, are even.
            _nextHalfSecond += MacintoshMachine.ClocksPerSecond / 2;
            if (_secondEnds) { RealTimeClock.Tick(); }
            Via.CA2 = !_secondEnds;
            _secondEnds = !_secondEnds;
        }

        int elapsed = (int)Math.Min(clock - Scc.Now, int.MaxValue);
        Scc.RunTo(clock);
        LocalTalk?.RunTo(clock);
        ModemPort.Sender.Advance(elapsed);
        PrinterPort.Sender.Advance(elapsed);
        Printer?.Advance(elapsed);
        if (clock >= Mouse.NextEvent)
        {
            Mouse.Advance(clock);
            ModemInputsChanged();
        }

        _verticalSync = sync;
        _nextOther = Math.Min(nextVideo, _nextHalfSecond);
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
    {
        LastAddress = address;
        LastStrobes = access.Strobes;
        LastWasProgram = access.IsProgram;
        if (access.IsInterruptAcknowledge)
        {
            // The acknowledge cycle's address is at the top of memory, where the PALs give VPA.
            value = 0;
            LastOperation = BusOperation.InterruptAcknowledge;
            LastValue = 0;
            return PeripheralResponse;
        }

        BusResponse response;
        value = Undriven;
        MacMemoryArea area = AccessArea(address);
        switch (area)
        {
            case MacMemoryArea.Ram:
                value = BinaryPrimitives.ReadUInt16BigEndian(_ram.AsSpan(RamIndex(address)));
                response = BusResponse.AcknowledgedAfter(Video.MemoryWait(_clock));
                break;
            case MacMemoryArea.Rom:
                value = BinaryPrimitives.ReadUInt16BigEndian(_rom.AsSpan(RomIndex(address)));
                response = BusResponse.AcknowledgedAfter(SlotWait);
                break;
            case MacMemoryArea.Scc:
                if ((address & A21) == 0) { value = ReadScc(address, access.Strobes); }
                response = SccResponse();
                break;
            case MacMemoryArea.Iwm:
                Drives.SetSpeed(Video.DiskSpeed.Speed);
                byte read = Swim?.Read(Register(address), IwmClock) ?? Iwm.Read(Register(address), IwmClock);
                value = (ushort)(0xFF00 | read);
                response = BusResponse.AcknowledgedAfter(SlotWait);
                break;
            case MacMemoryArea.Via:
                RunViaTo(_clock + (ulong)PeripheralClocks - ClocksPerViaCycle);
                Via.PortAInput = PortA;
                Via.PortBInput = PortB;
                value = (ushort)((Via.Read((byte)Register(address)) << 8) | LowByte(address));
                response = PeripheralResponse;
                break;
            case MacMemoryArea.Scsi:
                if (IsUnanswered(address))
                {
                    HeldClocks = BusErrorClocks;
                    response = BusResponse.BusError;
                    break;
                }

                if ((access.Strobes & M68000DataStrobes.Upper) != 0) { value = ReadScsi(address); }
                response = BusResponse.AcknowledgedAfter(SlotWait);
                break;
            case MacMemoryArea.Phase:
                value = (ushort)(0xFF00 | LowByte(address));
                response = PeripheralResponse;
                break;
            default:
                response = IsPeripheral(address) ? PeripheralResponse : BusResponse.AcknowledgedAfter(SlotWait);
                break;
        }

        LastOperation = BusOperation.Read;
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

        // The 68000 puts a byte it writes on both halves of the bus.
        byte high = access.Strobes == M68000DataStrobes.Lower ? (byte)value : (byte)(value >> 8);
        byte low = access.Strobes == M68000DataStrobes.Upper ? (byte)(value >> 8) : (byte)value;
        MacMemoryArea area = AccessArea(address);
        if (_isSE && area == MacMemoryArea.Rom && (address & AddressMask) >> MegabyteShift == 0)
        {
            // The overlay is for reads; a write goes nowhere, as memory is at $600000 then.
            area = MacMemoryArea.None;
        }

        switch (area)
        {
            case MacMemoryArea.Ram:
                int index = RamIndex(address);
                if ((access.Strobes & M68000DataStrobes.Upper) != 0) { _ram[index] = high; }
                if ((access.Strobes & M68000DataStrobes.Lower) != 0) { _ram[index + 1] = low; }
                return BusResponse.AcknowledgedAfter(Video.MemoryWait(_clock));
            case MacMemoryArea.Scc:
                if ((access.Strobes & M68000DataStrobes.Lower) != 0 && (!_isSE || (address & A21) != 0))
                {
                    WriteScc(address, high);
                }

                return SccResponse();
            case MacMemoryArea.Iwm:
                Drives.SetSpeed(Video.DiskSpeed.Speed);
                if (Swim is not null) { Swim.Write(Register(address), low, IwmClock); }
                else { Iwm.Write(Register(address), low, IwmClock); }

                return BusResponse.AcknowledgedAfter(SlotWait);
            case MacMemoryArea.Scsi:
                if (IsUnanswered(address))
                {
                    HeldClocks = BusErrorClocks;
                    return BusResponse.BusError;
                }

                if ((access.Strobes & M68000DataStrobes.Lower) != 0) { WriteScsi(address, high); }
                return BusResponse.AcknowledgedAfter(SlotWait);
            case MacMemoryArea.Via:
                RunViaTo(_clock + (ulong)PeripheralClocks - ClocksPerViaCycle);
                Via.PortAInput = PortA;
                Via.PortBInput = PortB;
                Via.Write((byte)Register(address), high);
                OutputsChanged();
                return PeripheralResponse;
            default:
                return IsPeripheral(address) ? PeripheralResponse : BusResponse.AcknowledgedAfter(SlotWait);
        }
    }

    /// <summary>
    ///  Gets what answers an address now.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>The area.</returns>
    public MacMemoryArea Area(uint address)
    {
        if (_isSE) { return SEArea(address); }
        switch ((address & AddressMask) >> 21)
        {
            case 0 or 1 when !IsOverlaid:
            case 3 when IsOverlaid:
                return MacMemoryArea.Ram;
            case 3 when _isPlus:
                return MacMemoryArea.None;
            case 2 when _isPlus && (address & (A19 | A20)) == (A19 | A20):
                return MacMemoryArea.Scsi;
            case <= 3:
                return (address & A20) == 0 && (!_isPlus || (address & A17) == 0)
                    ? MacMemoryArea.Rom
                    : MacMemoryArea.None;

            case 4 or 5:
                return MacMemoryArea.Scc;
            case 6:
                return MacMemoryArea.Iwm;
            default:
                return (address & A20) == 0
                    ? MacMemoryArea.Via
                    : (address & A19) == 0 ? MacMemoryArea.Phase : MacMemoryArea.None;
        }
    }

    // The Macintosh SE's map, by A20-A23, where a block of 1 MB that isn't here is free.
    private MacMemoryArea SEArea(uint address)
    {
        bool isUpperHalf = (address & A19) != 0;
        return ((address & AddressMask) >> MegabyteShift) switch
        {
            0 when IsOverlaid => MacMemoryArea.Rom,
            < 4 => IsOverlaid ? MacMemoryArea.None : MacMemoryArea.Ram,
            4 => MacMemoryArea.Rom,
            5 when isUpperHalf => MacMemoryArea.Scsi,
            6 or 7 when IsOverlaid => MacMemoryArea.Ram,
            9 or 11 => MacMemoryArea.Scc,
            13 => MacMemoryArea.Iwm,
            14 when isUpperHalf => MacMemoryArea.Via,
            _ => MacMemoryArea.None
        };
    }

    // The area of an access, which on the Macintosh SE can end the overlay.
    private MacMemoryArea AccessArea(uint address)
    {
        if (_isSE && (address & AddressMask) >> 21 == 2) { IsOverlaid = false; }
        return Area(address);
    }

    // Whether the Macintosh SE's gate array holds a DMA access of the SCSI controller until it gives a bus error. The
    // disks here answer at once, so that DRQ is asserted now or will not be.
    private bool IsUnanswered(uint address) =>
        _isSE && (address & ScsiAcknowledge) != 0 && Scsi is { DmaRequest: false };

    /// <summary>
    ///  Reads the byte the 68000 would read at an address, without side effects.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>
    ///  The byte; <c>$FF</c> for the serial and disk controllers, whose reads change them, and for an undriven byte.
    /// </returns>
    public byte Peek(uint address)
    {
        bool isOdd = (address & 1) != 0;
        return Area(address) switch
        {
            MacMemoryArea.Ram => _ram[RamIndex(address) | (isOdd ? 1 : 0)],
            MacMemoryArea.Rom => _rom[RomIndex(address) | (isOdd ? 1 : 0)],
            MacMemoryArea.Via when !isOdd => Via.Peek((byte)Register(address), PortA, PortB),
            MacMemoryArea.Via or MacMemoryArea.Phase when isOdd => LowByte(address),
            MacMemoryArea.Scsi when !isOdd =>
                Scsi?.Peek((address & ScsiAcknowledge) == 0 ? ScsiRegister(address) : ScsiInputData) ?? 0xFF,

            _ => 0xFF
        };
    }

    /// <summary>
    ///  Writes a byte of main memory where the 68000 reads it, for a debugger.
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether main memory answers the address.</returns>
    public bool TryPoke(uint address, byte value)
    {
        if (Area(address) != MacMemoryArea.Ram) { return false; }
        _ram[RamIndex(address) | (int)(address & 1)] = value;
        return true;
    }

    // The clocks of a VPA cycle that starts now: to the first of E's falls at least ten on.
    private int PeripheralClocks
    {
        get
        {
            int sinceFall = (int)(_clock % ClocksPerViaCycle);
            return sinceFall == 0 ? ClocksPerViaCycle : (2 * ClocksPerViaCycle) - sinceFall;
        }
    }

    private BusResponse PeripheralResponse => BusResponse.Peripheral.Delayed(PeripheralClocks - ShortestCycle);

    // The clocks to the end of the first slot a whole cycle fits before.
    private int SlotWait => (int)((0u - (uint)_clock) & (uint)((_isSE ? SeSlotClocks : MacVideo.SlotClocks) - 1));

    // Ends a cycle of the serial controller.
    private BusResponse SccResponse()
    {
        if (!_isSE) { return BusResponse.AcknowledgedAfter(SccWait); }

        ulong start = Math.Max(_clock + (ulong)SlotWait, _sccFree);
        start += start & (SeSlotClocks - 1);
        int wait = (int)(start - _clock) + SeSccDelay;
        _sccFree = _clock + (ulong)wait + ShortestCycle + SeSccRecovery;
        return BusResponse.AcknowledgedAfter(wait);
    }

    // The clocks beyond four to the end of the first second slot at least five clocks on.
    private int SccWait
    {
        get
        {
            int start = (int)(_clock % SccSlotClocks);
            int end = (start + SccShortestCycle + SccSlotClocks - 1) & ~(SccSlotClocks - 1);
            return end - start - ShortestCycle;
        }
    }

    // Runs the VIA to a clock, which for its own access is the start of the E cycle that ends with the access.
    private void RunViaTo(ulong clock)
    {
        while (_nextVia <= clock)
        {
            _viaClock.Advance();
            if (Via.OutputVersion != _outputVersion) { OutputsChanged(); }
            Audio.Tick((byte)(Video.SoundWord >> 8), _soundOn, _volume);
            _nextVia += ClocksPerViaCycle;
        }
    }

    // What drives the VIA's port B: the clock's data, the mouse's lines and horizontal blanking, or on the Macintosh SE
    // the clock's data and the transceiver's interrupt.
    private byte PortB
    {
        get
        {
            byte low = 0;
            if (!_clockOutput) { low |= ClockData; }
            if (Adb is not null) { return (byte)~(low | (Adb.InterruptRequested ? AdbInterruptOff : 0)); }
            if (Mouse.ButtonPressed) { low |= MouseButton; }
            if (!Mouse.X2) { low |= MouseX2; }
            if (!Mouse.Y2) { low |= MouseY2; }
            if (!Video.HorizontalBlank) { low |= HorizontalBlank; }
            return (byte)~low;
        }
    }

    // Sends a character the serial controller has transmitted from its port, if the controller's RTS has the port's
    // line driver on ("The Macintosh Hardware", the SCC).
    private void Transmit(bool channelB, byte value)
    {
        SccSerialPort port = channelB ? PrinterPort : ModemPort;
        if (port.RequestToSend) { port.Send(value); }
    }

    // The serial controller's modem inputs, which are asserted low. The mouse's interrupt lines are on the DCD pins.
    // The ports' handshake lines are on the CTS pins, not inverted: a device that is ready has its line at a positive
    // voltage, which leaves CTS off, and one that isn't asserts CTS; the ROM's driver holds its output while CTS is on.
    private void ModemInputsChanged()
    {
        bool isModemHeld = ModemPort is not null && !ModemPort.FarEndReady;
        bool isPrinterHeld = PrinterPort is not null && !PrinterPort.FarEndReady;
        Scc.SetModemInputs(channelB: false, carrierDetect: !_isSE && !Mouse.X1, clearToSend: isModemHeld);
        Scc.SetModemInputs(channelB: true, carrierDetect: !_isSE && !Mouse.Y1, clearToSend: isPrinterHeld);
    }

    // What drives the VIA's port A: on PA7 both channels' W/REQ outputs, either of which pulls it low, and on the
    // Macintosh Classic PA3, low.
    private byte PortA
    {
        get
        {
            int high = 0xFF;
            if (Scc.Requests(channelB: false) || Scc.Requests(channelB: true)) { high &= 0x7F; }
            if (_isClassic) { high &= ~IsNotClassic; }
            return (byte)high;
        }
    }

    private static bool IsPeripheral(uint address) => (address & AddressMask) >> 21 == 7;

    // The registers of the VIA and the disk controller are on A9-A12.
    private static int Register(uint address) => (int)(address >> RegisterShift) & 0xF;

    // The low half of the bus at an address with VPA: the phase bit, in step, on D0 while A19 is low. The Macintosh SE
    // has no phase bit, and nothing drives the low half there.
    private byte LowByte(uint address) => (address & A19) == 0 && !_isSE ? (byte)0xFE : (byte)0xFF;

    // With 2.5 MB, the last half a megabyte repeats through the second 2 MB.
    private int RamIndex(uint address)
    {
        int index = (int)address & _ramMask;
        return index < _ram.Length ? index : TwoMegabytes | (index & (HalfMegabyte - 2));
    }

    private int RomIndex(uint address) => (int)address & (_rom.Length - 2);

    // The SCSI controller's registers are on A4-A6, its read strobe is UDS and its write strobe LDS, and A9 has the
    // access select it with DACK, which moves the data of a DMA transfer whatever the register.
    private static int ScsiRegister(uint address) => (int)(address >> ScsiRegisterShift) & 7;

    private ushort ReadScsi(uint address)
    {
        if (Scsi is null) { return Undriven; }
        byte value = (address & ScsiAcknowledge) == 0 ? Scsi.Read(ScsiRegister(address)) : Scsi.ReadDma();
        return (ushort)((value << 8) | 0xFF);
    }

    private void WriteScsi(uint address, byte value)
    {
        if ((address & ScsiAcknowledge) == 0) { Scsi?.Write(ScsiRegister(address), value); }
        else { Scsi?.WriteDma(value); }
    }

    private ushort ReadScc(uint address, M68000DataStrobes strobes)
    {
        if ((strobes & M68000DataStrobes.Lower) != 0)
        {
            Scc.Reset();
            return Undriven;
        }

        bool channelB = (address & SccChannelA) == 0;
        byte value = (address & SccData) == 0 ? Scc.ReadControl(channelB) : Scc.ReadData(channelB);
        return (ushort)((value << 8) | 0xFF);
    }

    private void WriteScc(uint address, byte value)
    {
        if ((address & A21) == 0)
        {
            Scc.Reset();
            return;
        }

        bool channelB = (address & SccChannelA) == 0;
        if ((address & SccData) == 0) { Scc.WriteControl(channelB, value); }
        else { Scc.WriteData(channelB, value); }
    }

    // Takes the VIA's outputs to what they drive.
    private void OutputsChanged()
    {
        _outputVersion = Via.OutputVersion;
        if (!_isSE) { Keyboard.DataChanged(Via.CB2IsOutput && !Via.CB2Output, _nextVia); }
        _soundOn = (Via.PortB & SoundOff) == 0;
        byte a = Via.PortAOutput;
        byte b = Via.PortBOutput;
        uint outputs = (uint)(a | (b << 8));
        if (outputs == _outputs) { return; }
        _outputs = outputs;
        _volume = a & VolumeMask;
        Drives.Select((a & DriveSelect) != 0);
        Video.ShowsAlternateScreen = (a & AlternateScreenOff) == 0;
        if (Adb is not null)
        {
            Drives.SelectUpper(!_isClassic && (a & LowerDrive) == 0);
            Adb.State = (b >> AdbStateShift) & AdbTransceiver.IdleState;
            _scsiInterrupts = (b & ScsiInterruptOff) == 0;
        }
        else
        {
            IsOverlaid = (a & OverlayOn) != 0;
            Video.ReadsAlternateSound = (a & AlternateSoundOff) == 0;
        }

        RealTimeClock.Enabled = (b & ClockDisable) == 0;
        if (!RealTimeClock.Enabled) { _clockOutput = true; }
        bool clock = (b & ClockClock) != 0;
        if (clock == _clockLine) { return; }
        _clockLine = clock;

        // The clock takes a bit as its clock rises and gives the next as it falls.
        if (clock) { RealTimeClock.ClockIn((b & ClockData) != 0); }
        else { _clockOutput = RealTimeClock.ClockOut(); }
    }
}
