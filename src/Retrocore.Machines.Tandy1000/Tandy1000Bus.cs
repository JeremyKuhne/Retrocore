// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The Tandy 1000's memory and I/O, and the wait states that each asks of the 8088.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>Tandy 1000 SX Technical Reference Manual</i>, whose I/O map (pages 33 to 47) both models share
///   but for what is said here, and the <i>Tandy 1000 Service Manual</i>.
///  </para>
///  <para>
///   Memory: the CPU's own RAM from <c>00000h</c>; 128K that the video shares, at the multiple of 128K that port
///   <c>A0h</c> bits 1 to 3 give; a window on 32K of it at <c>B8000h</c>; and the BIOS at <c>F0000h</c>. The BIOS puts
///   the shared RAM right after the other, so that the two are one. The manual gives no place for it past <c>80000h</c>,
///   and it answers nowhere then. An address or a port where nothing answers reads <c>FFh</c>.
///  </para>
///  <para>
///   Every port cycle takes one wait state (the SX's DMA chip, "DMA READY"), DMA's as well as the CPU's, and a write to the sound chip as many as
///   its 32 clocks need. The shared RAM gives the video and the CPU turns of 279 ns, four dots each, and holds READY
///   until the CPU's turn has gone by. The manual bounds that hold (<c>VIDWAIT</c>, 35 to 600 ns) without giving a cycle's
///   exact place in it, so the turns are taken from the start of the 6845's characters, which gives none, one or two
///   wait states at 4.77 MHz. The BIOS and the CPU's own RAM need none.
///  </para>
///  <para>
///   The SX has DMA on its board, and the 1000 on the board that brings its memory past 128K. Channel 0 refreshes the
///   CPU's own RAM each time the timer's counter 1 ends, and channel 2 is the floppy controller's.
///  </para>
///  <para>
///   A slot can have an <see cref="XtFixedDiskAdapter"/> at <c>320h</c>, the ports that the manual's map keeps for a
///   hard disk, with its BIOS at <c>C8000h</c>, on DMA channel 3 and IRQ 2. An XT's adapter asks on IRQ 5, which is the
///   vertical sync's here.
///  </para>
///  <para>
///   The SX's slots can have a <see cref="Vga"/>, which holds the CPU's cycles at its memory with the slots' READY line;
///   DMA there gets the same wait as elsewhere. The SX's BIOS looks for a display card's ROM from
///   <c>C0000h</c> with the board's own video off (port <c>A0h</c> bit 0), and leaves it off for a card with a color
///   monitor. The 1000's looks only from <c>C8000h</c>, so it would never start the card's. When the board's video and
///   the card are both at a port or an address, both take a write and the board's gives the byte read.
///  </para>
///  <para>
///   All 16 address lines decode the computer's own ports, not the PC's ten, so none of them answers past <c>3FFh</c>
///   (the service manual's notes on its I/O map). The RS-232 board, the Ad Lib card and the MIDI
///   card look at A0 to A9 alone, so their ports repeat past there, as at <c>7F8h</c>.
///  </para>
/// </remarks>
public sealed partial class Tandy1000Bus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    /// <summary>
    ///  The RAM the video shares.
    /// </summary>
    public const int SharedSize = Tandy1000Video.MemorySize;

    /// <summary>
    ///  The most RAM there can be, 640K with the video's.
    /// </summary>
    public const int MaximumMemory = 0xA0000;

    private const byte OpenBus = 0xFF;
    private const uint WindowStart = 0xB8000;
    private const uint WindowSize = 0x8000;
    private const uint AdapterRomStart = 0xC8000;
    private const uint RomStart = 0xF0000;

    // The timer's clock is the dot clock's twelfth, and a turn at the shared RAM is four dots of every eight.
    private const int DotsPerTimerClock = 12;
    private const int DotsPerTurnPair = 8;

    private const int AcknowledgeDots = 72;

    private const int TimerLine = 0;
    private const int KeyboardLine = 1;
    private const int ChannelLine = 2;
    private const int SerialLine = 4;
    private const int VerticalSyncLine = 5;
    private const int FloppyLine = 6;
    private const int PrinterLine = 7;

    private readonly byte[] _bios;
    private readonly byte[] _ram;
    private readonly bool _isSx;
    private readonly Vga? _vga;

    private int _timerDots;
    private int _turnDots;
    private byte _driveControl;
    private bool _swapsDrives;
    private byte _printerData;
    private byte _printerControl;
    private int _printerDots;
    private bool _adaptersAwake = true;
    private ulong _asleepDots;
    private int _lastClockDots = Tandy1000Timing.DotsPerSlowClock;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">The ROMs. The fixed disk adapter is there when its BIOS is.</param>
    /// <param name="memory">The RAM in bytes, the shared 128K included.</param>
    /// <param name="serial">The RS-232 board.</param>
    /// <param name="soundCard">The sound card.</param>
    /// <param name="hasMidiCard">Whether a slot has the MIDI card.</param>
    /// <param name="vga">The VGA in a slot, or null for none.</param>
    /// <param name="driveKinds">The floppy drives.</param>
    internal Tandy1000Bus(
        Tandy1000Model model,
        Tandy1000Roms roms,
        int memory,
        Tandy1000Serial serial,
        PcSoundCard soundCard,
        bool hasMidiCard,
        Vga? vga,
        ReadOnlySpan<Upd765DriveKind> driveKinds)
    {
        _isSx = model == Tandy1000Model.Tandy1000Sx;
        _vga = vga;
        _bios = roms.Bios.ToArray();
        _ram = new byte[memory - SharedSize];
        if (_isSx || _ram.Length != 0) { Dma = new(); }
        Video = new(roms.Characters.Span, extended: _isSx);
        if (soundCard == PcSoundCard.AdLib) { AdLib = new(); }
        Sound = new(speakerSwitch: _isSx, AdLib);
        if (hasMidiCard) { Midi = new(Tandy1000Timing.Dots); }
        Typing = new(Keyboard);
        Floppy = new((int)Math.Round(Tandy1000Timing.Dots.Hertz), driveKinds);
        PrinterPort = new((int)Math.Round(Tandy1000Timing.Dots.Hertz), "ports 378h to 37Ah");
        if (serial != Tandy1000Serial.None)
        {
            Serial = PcSerialAdapter.ForTandy1000(serial == Tandy1000Serial.Mouse ? new() : null);
        }

        Action wake = WakeAdapters;
        Keyboard.Wake = Typing.Wake = Joysticks.Wake = PrinterPort.Wake = wake;
        Serial?.SetWake(wake);
        Midi?.Unit.Wake = wake;
        if (!roms.FixedDisk.IsEmpty)
        {
            FixedDisks = new(roms.FixedDisk, (int)Math.Round(Tandy1000Timing.Dots.Hertz), ChannelLine);
        }

        Timer.SetGate(0, level: true);
        Timer.SetGate(1, level: true);
        Reset();
    }

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public Tandy1000Video Video { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public Tandy1000Sound Sound { get; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public Tandy1000Keyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public Tandy1000Typing Typing { get; }

    /// <summary>
    ///  Gets the joysticks.
    /// </summary>
    public Tandy1000Joysticks Joysticks { get; } = new();

    /// <summary>
    ///  Gets the interrupt controller, at ports <c>20h</c> and <c>21h</c>, which repeat to <c>27h</c>.
    /// </summary>
    public Pic8259 Interrupts { get; } = new();

    /// <summary>
    ///  Gets the timer, at ports <c>40h</c> to <c>43h</c>, which repeat to <c>47h</c>.
    /// </summary>
    public Pit8253 Timer { get; } = new();

    /// <summary>
    ///  Gets the parallel interface at ports <c>60h</c> to <c>63h</c>, which repeat to <c>67h</c>: an 8255 in the
    ///  1000, and part of a Tandy chip with no control register in the SX.
    /// </summary>
    public Ppi8255 Ppi { get; } = new();

    /// <summary>
    ///  Gets the floppy controller and its drives.
    /// </summary>
    public Upd765FloppyDrives Floppy { get; }

    /// <summary>
    ///  Gets the printer port.
    /// </summary>
    public ParallelPort PrinterPort { get; }

    /// <summary>
    ///  Gets the RS-232 board, or null without one.
    /// </summary>
    public PcSerialAdapter? Serial { get; }

    /// <summary>
    ///  Gets the Ad Lib card, or null without one.
    /// </summary>
    public AdLibCard? AdLib { get; }

    /// <summary>
    ///  Gets the MIDI card, or null without one.
    /// </summary>
    public Mpu401Card? Midi { get; }

    /// <summary>
    ///  Gets the fixed disk adapter, or null without one.
    /// </summary>
    public XtFixedDiskAdapter? FixedDisks { get; }

    /// <summary>
    ///  Gets the BIOS.
    /// </summary>
    public ReadOnlySpan<byte> Bios => _bios;

    /// <summary>
    ///  Gets the RAM that is the CPU's alone.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets port <c>A0h</c>: bit 0 turns the video's addresses off (SX), 1 to 3 place the shared RAM. Bit 7, the NMI's
    ///  enable, and the SX's bit 4, for 256K of video RAM, change nothing here, as neither is there.
    /// </summary>
    public byte MemoryControl { get; private set; }

    /// <summary>
    ///  Gets the dots that have gone by since power-on.
    /// </summary>
    public ulong Dots { get; private set; }

    /// <summary>
    ///  Gets the dots of a CPU clock: 3, or 2 for the SX's 7.16 MHz.
    /// </summary>
    public int DotsPerClock => _isSx && (Ppi.PortC & 0x08) != 0
        ? Tandy1000Timing.DotsPerFastClock
        : Tandy1000Timing.DotsPerSlowClock;

    private uint SharedStart => (uint)((MemoryControl >> 1) & 7) * SharedSize;

    private bool VideoDecodes => !_isSx || (MemoryControl & 1) == 0;

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public Tandy1000MemoryArea AreaAt(uint address)
    {
        address &= 0xFFFFF;
        if (address >= RomStart) { return Tandy1000MemoryArea.Rom; }
        if (address >= MaximumMemory)
        {
            if (address - WindowStart < WindowSize && VideoDecodes) { return Tandy1000MemoryArea.VideoWindow; }
            if (FixedDisks is not null && address - AdapterRomStart < XtFixedDiskAdapter.RomSize)
            {
                return Tandy1000MemoryArea.AdapterRom;
            }

            return _vga?.AreaAt(address) switch
            {
                PcMemoryArea.Video => Tandy1000MemoryArea.DisplayCard,
                PcMemoryArea.AdapterRom => Tandy1000MemoryArea.DisplayCardRom,
                _ => Tandy1000MemoryArea.Empty
            };
        }

        if (address - SharedStart < SharedSize) { return Tandy1000MemoryArea.SharedRam; }
        return address < _ram.Length ? Tandy1000MemoryArea.Ram : Tandy1000MemoryArea.Empty;
    }

    /// <summary>
    ///  Reads memory for a debugger; nothing changes by it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address)
    {
        address &= 0xFFFFF;
        return AreaAt(address) switch
        {
            Tandy1000MemoryArea.Ram => _ram[address],
            Tandy1000MemoryArea.SharedRam => Video.PeekMemory((int)(address - SharedStart)),
            Tandy1000MemoryArea.VideoWindow => Video.PeekMemory(Video.WindowAddress((int)(address - WindowStart))),
            Tandy1000MemoryArea.Rom => _bios[address & (uint)(_bios.Length - 1)],
            Tandy1000MemoryArea.AdapterRom when FixedDisks is { } disks => disks.Rom[(int)(address - AdapterRomStart)],
            Tandy1000MemoryArea.DisplayCard or Tandy1000MemoryArea.DisplayCardRom when _vga is { } vga =>
                vga.PeekMemory(address),
            _ => OpenBus
        };
    }

    /// <summary>
    ///  Writes memory for a debugger, as the CPU would; a write to ROM or to nothing is lost.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void Poke(uint address, byte value)
    {
        address &= 0xFFFFF;
        switch (AreaAt(address))
        {
            case Tandy1000MemoryArea.Ram:
                _ram[address] = value;
                break;
            case Tandy1000MemoryArea.SharedRam:
                Video.WriteMemory((int)(address - SharedStart), value);
                break;
            case Tandy1000MemoryArea.VideoWindow:
                Video.WriteMemory(Video.WindowAddress((int)(address - WindowStart)), value);
                if (_vga is { } vga && vga.AreaAt(address) == PcMemoryArea.Video) { vga.WriteMemory(address, value); }
                break;
            case Tandy1000MemoryArea.DisplayCard:
                _vga?.WriteMemory(address, value);
                break;
        }
    }

    // Reads memory for the CPU or DMA. A read of the card's fills its latches, also where the board gives the byte.
    private byte ReadMemory(uint address)
    {
        if (_vga is not { } vga || vga.AreaAt(address & 0xFFFFF) != PcMemoryArea.Video) { return Peek(address); }
        byte value = vga.ReadMemory(address & 0xFFFFF);
        return AreaAt(address) == Tandy1000MemoryArea.DisplayCard ? value : Peek(address);
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, I8086BusAccess access, out ushort value)
    {
        switch (access.Cycle)
        {
            case I8086BusCycle.IoRead:
                value = In((int)address);
                return BusResponse.AcknowledgedAfter(1);
            case I8086BusCycle.InterruptAcknowledge:
                value = Interrupts.Acknowledge();
                return BusResponse.Acknowledged;
            default:
                value = ReadMemory(address);
                return MemoryResponse(address);
        }
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I8086BusAccess access, ushort value)
    {
        if (access.Cycle != I8086BusCycle.IoWrite)
        {
            Poke(address, (byte)value);
            return MemoryResponse(address);
        }

        int port = (int)address;
        Out(port, (byte)value);
        int dotsPerClock = DotsPerClock;
        return BusResponse.AcknowledgedAfter(IsSound(port)
            ? ((Tandy1000Sound.WriteClocks * DotsPerSoundClock) + dotsPerClock - 1) / dotsPerClock
            : 1);
    }

    // The sound chip runs at a quarter of the dot clock.
    private const int DotsPerSoundClock = 4;

    private static bool IsSound(int port) => port >> 3 == 0xC0 >> 3;

    private BusResponse MemoryResponse(uint address) =>
        IsShared(address)
            ? BusResponse.AcknowledgedAfter(SharedWaits(DotsPerClock))
            : BusResponse.Acknowledged;

    // The CPU asks as T2 starts, a clock before this, and READY is first looked at as T2 ends, a dot of it going to the
    // chip's delay. The hold lasts to the end of the turn.
    private int SharedWaits(int dotsPerClock)
    {
        int asked = (_turnDots - dotsPerClock) & (DotsPerTurnPair - 1);
        int late = DotsPerTurnPair - asked - (dotsPerClock - 1);
        return late <= 0 ? 0 : (late + dotsPerClock - 1) / dotsPerClock;
    }

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The byte.</returns>
    internal byte In(int port)
    {
        switch (port >> 3)
        {
            case 0 or 0x08 >> 3 when Dma is not null:
                return Dma.Read(port);
            case 0x20 >> 3:
                return Interrupts.Read(port);
            case 0x40 >> 3:
                return Timer.Read(port);
            case 0x60 >> 3:
                WakeAdapters();
                Ppi.PortAInput = Keyboard.Data;
                Ppi.PortCInput = (byte)(Timer.Output(2) ? 0x20 : 0);
                return Ppi.Read(port);
            case 0x200 >> 3:
                WakeAdapters();
                return Joysticks.Read();
            case 0x320 >> 3 when FixedDisks is not null && (port & 4) == 0:
                return FixedDisks.ReadPort(port);
            case 0x378 >> 3:
                WakeAdapters();
                return ReadPrinter(port);
            case 0x3D0 >> 3 or 0x3D8 >> 3 when VideoDecodes:
                // The card sees the read too: its status register's makes the attribute controller expect an address.
                if (_vga is { } other && other.HasPort(port)) { other.ReadPort(port); }
                return Video.Read(port);
            case 0x3F0 >> 3 when (port & 4) != 0:
                return (port & 1) != 0 ? Floppy.Controller.ReadData() : Floppy.Controller.ReadStatus();
            default:
                if (_vga is { } vga && vga.HasPort(port)) { return vga.ReadPort(port); }
                if (Serial is { } serial && serial.HasPort(port)) { return serial.ReadPort(port); }
                if (Midi is { } midi && midi.HasPort(port)) { return midi.ReadPort(port); }
                return AdLib is { } card && card.HasPort(port) ? card.ReadPort(port) : OpenBus;
        }
    }

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The byte.</param>
    internal void Out(int port, byte value)
    {
        if (_vga is { } vga && vga.HasPort(port)) { vga.WritePort(port, value); }
        switch (port >> 3)
        {
            case 0 or 0x08 >> 3 when Dma is not null:
                Dma.Write(port, value);
                break;
            case 0x80 >> 3:
                _dmaPages[port & 3] = (byte)(value & 0x0F);
                break;
            case 0x20 >> 3:
                Interrupts.Write(port, value);
                break;
            case 0x40 >> 3:
                Timer.Write(port, value);
                break;
            case 0x60 >> 3:
                WakeAdapters();
                if (!_isSx || (port & 3) != 3) { Ppi.Write(port, value); }
                PortsChanged();
                break;
            case 0xA0 >> 3:
                MemoryControl = value;
                break;
            case 0xC0 >> 3:
                Sound.Write(value);
                break;
            case 0x200 >> 3:
                WakeAdapters();
                Joysticks.Write();
                break;
            case 0x320 >> 3 when FixedDisks is not null && (port & 4) == 0:
                FixedDisks.WritePort(port, value);
                break;
            case 0x378 >> 3:
                WakeAdapters();
                WritePrinter(port, value);
                break;
            case 0x3D0 >> 3 or 0x3D8 >> 3 when VideoDecodes:
                Video.Write(port, value);
                break;
            case 0x3F0 >> 3 when _isSx && (port & 7) == 1:
                _swapsDrives = (value & 2) != 0;
                SelectDrive();
                break;
            case 0x3F0 >> 3 when (port & 4) == 0:
                WriteDriveControl(value);
                break;
            case 0x3F0 >> 3 when (port & 1) != 0:
                Floppy.Controller.WriteData(value);
                break;
            default:
                if (Serial is { } serial && serial.HasPort(port)) { serial.WritePort(port, value); }
                if (Midi is { } midi && midi.HasPort(port)) { midi.WritePort(port, value); }
                if (AdLib is { } card && card.HasPort(port)) { card.WritePort(port, value); }
                break;
        }
    }

    // What ports 61h and 62h drive.
    private void PortsChanged()
    {
        byte control = Ppi.PortB;
        Timer.SetGate(2, (control & 0x01) != 0);
        Sound.Control = control;
        TimerSounds();
        Keyboard.Clear = (control & 0x80) != 0;
        Video.DotsPerClock = DotsPerClock;
    }

    // Port 61h bit 1 lets the timer's wave out.
    private void TimerSounds() => Sound.Timer = (Ppi.PortB & 0x02) != 0 && Timer.Output(2);

    // Bits 0 and 1 the drive, 2 clear resets the controller, 3 lets its interrupt out, 4 and 5 the motors, which share
    // one line, and 6 its terminal count.
    private void WriteDriveControl(byte value)
    {
        int rising = value & ~_driveControl;
        _driveControl = value;
        SelectDrive();
        for (int drive = 0; drive < Floppy.DriveCount; drive++) { Floppy.SetMotor(drive, (value & 0x30) != 0); }
        Floppy.Controller.ResetLine = (value & 0x04) == 0;
        if ((rising & 0x40) != 0) { Floppy.Controller.TerminalCount(); }
    }

    // The SX's port 3F1h makes drive A drive B and B A. The manual gives no bit's number: the BIOS writes 0 each time it
    // starts, and then 2 when F3 is held.
    private void SelectDrive()
    {
        int drive = _driveControl & 3;
        Floppy.Select(drive >= 2 ? -1 : _swapsDrives ? drive ^ 1 : drive);
    }

    // Status bits: 3 error, 4 select, 5 the end of the paper, 6 acknowledge and 7 busy. The manual has 5 at 0 for that,
    // but it is the PC's 1.
    private byte ReadPrinter(int port)
    {
        switch (port & 3)
        {
            case 0:
                return _printerData;
            case 1:
                // The lines whose bits are 0 while they are active, and the unused ones.
                PrinterLines lines = PrinterPort.Lines;
                int status = 0xCF;
                if (lines.HasFlag(PrinterLines.Fault)) { status &= ~0x08; }
                if (lines.HasFlag(PrinterLines.Acknowledge)) { status &= ~0x40; }
                if (lines.HasFlag(PrinterLines.Busy)) { status &= ~0x80; }
                if (lines.HasFlag(PrinterLines.Selected)) { status |= 0x10; }
                if (lines.HasFlag(PrinterLines.PaperOut)) { status |= 0x20; }
                return (byte)status;
            case 2:
                return (byte)(0xE0 | _printerControl);
            default:
                return OpenBus;
        }
    }

    private void WritePrinter(int port, byte value)
    {
        switch (port & 3)
        {
            case 0:
                _printerData = value;
                break;
            case 2:
                // The connector's strobe is low while bit 0 is set, as the BIOS uses it.
                bool strobes = (value & ~_printerControl & 1) != 0;
                _printerControl = (byte)(value & 0x1F);
                if (strobes)
                {
                    CatchUpAdapters();
                    _printerDots = 0;
                    PrinterPort.Strobe(_printerData);
                }

                break;
        }
    }

    // Without a printer the port acknowledges a character until it is next advanced, which here is 5 us, the shortest
    // time of the usual printers, so that the interrupt is seen.
    private void AdvancePrinter(int dots)
    {
        _printerDots += dots;
        if (PrinterPort.Printer is null && _printerDots < AcknowledgeDots) { return; }
        PrinterPort.Advance(_printerDots);
        _printerDots = 0;
    }

    /// <summary>
    ///  Runs one CPU clock of everything but the CPU.
    /// </summary>
    internal void Tick()
    {
        int dots = DotsPerClock;
        if (dots != _lastClockDots)
        {
            CatchUpAdapters();
            _lastClockDots = dots;
        }

        Dots += (ulong)dots;
        _turnDots = (_turnDots + dots) & (DotsPerTurnPair - 1);
        _timerDots += dots;
        if (_timerDots >= DotsPerTimerClock)
        {
            _timerDots -= DotsPerTimerClock;
            if (Timer.Clock())
            {
                RequestRefresh();
                TimerSounds();
                Interrupts.SetRequest(TimerLine, Timer.Output(0));
            }
        }

        if (_vga is { } vga) { AdvanceVga(vga, dots); }
        Video.Advance(dots);
        Sound.Advance(dots);
        if (_adaptersAwake)
        {
            TickAwake(dots);
            return;
        }

        Floppy.Controller.Advance(dots);
        AdvanceDma(dots);
        SampleVideoAndFloppy();
        _asleepDots += (uint)dots;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickAwake(int dots)
    {
        CatchUpAdapters();
        // A device callback during this clock can ask for another sample.
        _adaptersAwake = false;
        Joysticks.Advance(dots);
        if (Typing.IsActive) { Typing.Advance(dots); }
        if (Keyboard.IsActive) { Keyboard.Advance(dots); }
        Floppy.Controller.Advance(dots);
        AdvancePrinter(dots);
        AdvanceDma(dots);

        Interrupts.SetRequest(KeyboardLine, Keyboard.Interrupt);
        if (Serial is { } serial)
        {
            serial.Advance(dots);
            Interrupts.SetRequest(SerialLine, serial.InterruptRequests != 0);
        }

        Midi?.Advance(dots);
        FixedDisks?.Advance(dots);
        if (Midi is not null || FixedDisks is not null)
        {
            Interrupts.SetRequest(
                ChannelLine,
                FixedDisks is { Interrupt: true }
                    || _vga is { InterruptRequests: not 0 }
                    || Midi is { InterruptRequests: not 0 });
        }

        SampleVideoAndFloppy();
        Interrupts.SetRequest(
            PrinterLine,
            (_printerControl & 0x10) != 0 && PrinterPort.Lines.HasFlag(PrinterLines.Acknowledge));

        _adaptersAwake |= Joysticks.IsActive
            || Typing.IsActive
            || Keyboard.IsActive
            || !PrinterPort.IsIdle
            || Serial is { IsActive: true }
            || Midi is { Unit.IsActive: true }
            || FixedDisks is not null;
    }

    private void SampleVideoAndFloppy()
    {
        Interrupts.SetRequest(VerticalSyncLine, Video.VerticalSync);
        Interrupts.SetRequest(FloppyLine, (_driveControl & 0x08) != 0 && Floppy.Controller.Interrupt);
    }

    private void WakeAdapters() => _adaptersAwake = true;

    private void CatchUpAdapters()
    {
        if (_asleepDots == 0) { return; }
        Serial?.CatchUpIdle(_asleepDots);

        // The printer counter resets to zero, not to the overshoot, at the first clock reaching 72 dots.
        // A speed change can leave an uneven first interval; subsequent intervals divide evenly at either speed.
        int firstReset = (AcknowledgeDots - _printerDots + _lastClockDots - 1) / _lastClockDots * _lastClockDots;
        _printerDots = _asleepDots < (uint)firstReset
            ? _printerDots + (int)_asleepDots
            : (int)((_asleepDots - (uint)firstReset) % AcknowledgeDots);

        _asleepDots = 0;
    }

    /// <summary>
    ///  Resets what the board's reset line reaches; the RAM, the timer and the interrupt controller, which have no
    ///  reset, keep what they hold.
    /// </summary>
    internal void Reset()
    {
        WakeAdapters();
        Ppi.Reset();
        if (_isSx) { Ppi.Write(3, 0x98); }
        Ppi.PortBInput = 0;
        ResetDma();
        MemoryControl = 0;
        _printerControl = 0;
        Video.Reset();
        Serial?.Reset();
        FixedDisks?.Reset();
        AdLib?.Reset();
        Midi?.Reset();
        _vga?.Reset();
        _swapsDrives = false;
        WriteDriveControl(0);
        PortsChanged();
    }
}
