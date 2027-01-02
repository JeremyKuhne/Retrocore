// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Teletype;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The Altair's S-100 bus: RAM from address 0, the 88-2SIO serial board's two MC6850 ACIAs, the 88-SIO serial
///  board when the terminal is on it, the 88-ACR cassette interface, the 88-C700 printer interface when fitted, the
///  front panel's sense switches, and one card that another maker's machine can take too.
/// </summary>
/// <remarks>
///  <para>
///   Addresses past the RAM and the PROMs, and ports no board answers, read $FF, as the bus's pull-ups leave it. DBL at
///   $FF00 and MBL at $FE00, when fitted, answer their addresses in place of RAM, and writes there are lost. The
///   88-2SIO's first ACIA is at ports $10 (control and status) and $11 (data), with the terminal on its line unless it
///   is on the 88-SIO, at ports $00 and $01; the second ACIA, at $12 and $13, has nothing connected. The 88-ACR is an
///   88-SIO at ports $06 and $07, at 300 baud, with a cassette recorder. The 88-C700 is at ports $02 and $03.
///   <c>IN $FF</c> reads the sense switches, the front panel's high 8 switches.
///  </para>
///  <para>
///   The card, such as a North Star disk controller, answers its addresses in place of RAM as the PROMs do.
///  </para>
/// </remarks>
public sealed class AltairBus : IS100Bus
{
    /// <summary>
    ///  The 88-2SIO's first port, as its address jumpers come.
    /// </summary>
    public const byte SerialPort = 0x10;

    /// <summary>
    ///  The 88-SIO's status port, as its address jumpers come.
    /// </summary>
    public const byte SioPort = 0x00;

    /// <summary>
    ///  The 88-C700's status port, which MITS's software requires.
    /// </summary>
    public const byte PrinterPort = 0x02;

    /// <summary>
    ///  The 88-ACR's status port, as its address jumpers come.
    /// </summary>
    public const byte CassettePort = 0x06;

    /// <summary>
    ///  The 88-ACR's baud rate.
    /// </summary>
    public const int CassetteBaudRate = 300;

    /// <summary>
    ///  The port that reads the sense switches.
    /// </summary>
    public const byte SenseSwitchPort = 0xFF;

    /// <summary>
    ///  Where the DBL PROM is.
    /// </summary>
    public const ushort DblAddress = 0xFF00;

    /// <summary>
    ///  Where the MDBL PROM is.
    /// </summary>
    public const ushort MdblAddress = DblAddress;

    /// <summary>
    ///  Where the early DBL PROM is.
    /// </summary>
    public const ushort Dbl33Address = DblAddress;

    /// <summary>
    ///  Where the MBL PROM is.
    /// </summary>
    public const ushort MblAddress = 0xFE00;

    /// <summary>
    ///  Where the first of HDBL's two PROMs, the hard disk's loader, is.
    /// </summary>
    public const ushort HdblAddress = 0xFC00;

    /// <summary>
    ///  Where the second, HDBL's monitor, is.
    /// </summary>
    public const ushort HdblMonitorAddress = HdblAddress + AltairRoms.PromSize;

    // What reads get but for the card's addresses: RAM, the PROMs' bytes, and $FF where nothing answers.
    private readonly byte[] _memory = new byte[0x10000];

    // What answers each 256-byte page.
    private readonly AltairMemoryArea[] _areas = new AltairMemoryArea[0x100];

    /// <summary>
    ///  Builds the bus for a configuration.
    /// </summary>
    /// <param name="configuration">The boards and switches.</param>
    /// <param name="roms">The boot PROMs fitted.</param>
    /// <param name="card">The card in the slot, or null for none.</param>
    internal AltairBus(AltairConfiguration configuration, AltairRoms roms, IS100Card? card)
    {
        int ramSize = configuration.RamKilobytes * 1024;
        _memory.AsSpan(ramSize).Fill(0xFF);
        _areas.AsSpan(0, ramSize / 0x100).Fill(AltairMemoryArea.Ram);
        Card = card;
        for (int page = 0; card is not null && page < _areas.Length; page++)
        {
            switch (card.Answers((ushort)(page << 8)))
            {
                case MemoryKind.None:
                    break;
                case MemoryKind.Rom:
                    _areas[page] = AltairMemoryArea.CardRom;
                    break;
                case MemoryKind.Io:
                    _areas[page] = AltairMemoryArea.CardIo;
                    break;
                default:
                    throw new ArgumentException("The Altair takes no memory card.", nameof(card));
            }
        }

        FitProm(roms.Mbl, MblAddress, AltairMemoryArea.Mbl);
        FitProm(roms.Hdbl, HdblAddress, AltairMemoryArea.Hdbl);
        FitProm(roms.Dbl, DblAddress, AltairMemoryArea.Dbl);
        FitProm(roms.Mdbl, MdblAddress, AltairMemoryArea.Mdbl);
        FitProm(roms.Dbl33, Dbl33Address, AltairMemoryArea.Dbl33);
        if (configuration.DiskDrives > 0)
        {
            bool ReadsInterruptEnable() => InterruptEnable?.Invoke() == true;
            Disk = configuration.Minidisk
                ? new AltairMinidiskController(configuration.DiskDrives, ReadsInterruptEnable)
                : new AltairDiskController(configuration.DiskDrives, ReadsInterruptEnable);
        }

        int cycles = AltairTiming.CyclesPerCharacter(configuration.BaudRate);
        SerialA.CyclesPerCharacter = cycles;
        SerialB.CyclesPerCharacter = cycles;
        Teletype33? teletype = configuration.Teletype ? new() : null;
        if (configuration.Console == AltairConsole.Sio)
        {
            Sio = new(SioPort, cycles);
            Terminal = new(Sio, teletype);
        }
        else
        {
            Terminal = new(SerialA, teletype);
        }

        Terminal.UpperCase = configuration.UpperCase;
        if (configuration.CassetteInterface)
        {
            Acr = new(CassettePort, AltairTiming.CyclesPerCharacter(CassetteBaudRate));
            Cassette = new(Acr);
        }

        if (configuration.LinePrinter) { Printer = new(); }
        FrontPanel.Switches = configuration.Switches;
    }

    /// <summary>
    ///  Gets the 88-2SIO's first ACIA, which the terminal is on unless it is on the 88-SIO.
    /// </summary>
    public Acia6850 SerialA { get; } = new();

    /// <summary>
    ///  Gets the 88-2SIO's second ACIA, with nothing connected.
    /// </summary>
    public Acia6850 SerialB { get; } = new();

    /// <summary>
    ///  Gets the 88-SIO, which the terminal is on, or null when the terminal is on the 88-2SIO.
    /// </summary>
    public AltairSio? Sio { get; }

    /// <summary>
    ///  Gets the 88-ACR cassette interface's 88-SIO, or null without one.
    /// </summary>
    public AltairSio? Acr { get; }

    /// <summary>
    ///  Gets the 88-ACR's cassette recorder, or null without one.
    /// </summary>
    public AltairCassette? Cassette { get; }

    /// <summary>
    ///  Gets the 88-C700 printer interface, or null without one.
    /// </summary>
    public AltairPrinterCard? Printer { get; }

    /// <summary>
    ///  Gets the floppy controller, the 88-DCDD or the 88-MDS, or null without one.
    /// </summary>
    public AltairFloppyController? Disk { get; }

    /// <summary>
    ///  Gets the card in the slot, or null for none.
    /// </summary>
    public IS100Card? Card { get; }

    /// <summary>
    ///  Gets or sets what reads the 8080's INTE, which the floppy controller's status shows.
    /// </summary>
    internal Func<bool>? InterruptEnable { get; set; }

    /// <summary>
    ///  Gets the terminal.
    /// </summary>
    public AltairTerminal Terminal { get; }

    /// <summary>
    ///  Gets the front panel. The CPU runs at power-on, though a real panel's RUN/STOP flip-flop comes up either way.
    /// </summary>
    public S100FrontPanel FrontPanel { get; } = new(running: true);

    /// <summary>
    ///  Gets whether a board requests an interrupt on the bus's INT line.
    /// </summary>
    public bool Interrupt =>
        SerialA.Interrupt
            || SerialB.Interrupt
            || Sio?.Interrupt == true
            || Acr?.Interrupt == true
            || Printer?.Interrupt == true
            || Disk?.Interrupt == true;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (FrontPanel.DrivesData) { return FrontPanel.DataOut; }
        return _areas[address >> 8] < AltairMemoryArea.CardRom ? _memory[address] : ReadCard(address);
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (Area(address) == AltairMemoryArea.Ram) { _memory[address] = value; }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) =>
        _areas[address >> 8] < AltairMemoryArea.CardRom || Card is not { } card ? _memory[address] : card.Peek(address);

    /// <summary>
    ///  Gets what backs an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    /// <remarks>A PROM answers its addresses in place of RAM, as its board takes them on the bus.</remarks>
    public AltairMemoryArea Area(ushort address) => _areas[address >> 8];

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        if (FrontPanel.DrivesData) { return FrontPanel.DataOut; }

        // The 8080 puts the port on both halves of the address bus; the boards decode the low half.
        byte number = (byte)port;
        if (Board(number) is { } board) { return board.Read(number & 1); }
        if (Disk is { } disk && AltairFloppyController.Answers(number)) { return disk.Read(number); }
        return number switch
        {
            PrinterPort or PrinterPort + 1 => Printer?.Read(number & 1) ?? 0xFF,
            SerialPort or SerialPort + 1 => SerialA.Read(number & 1),
            SerialPort + 2 or SerialPort + 3 => SerialB.Read(number & 1),
            SenseSwitchPort => FrontPanel.HighSwitches,
            _ => 0xFF
        };
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte number = (byte)port;
        if (Board(number) is { } board)
        {
            board.Write(number & 1, value);
            return;
        }

        if (Disk is { } disk && AltairFloppyController.Answers(number))
        {
            disk.Write(number, value);
            return;
        }

        switch (number)
        {
            case PrinterPort:
            case PrinterPort + 1:
                Printer?.Write(number & 1, value);
                break;
            case SerialPort:
            case SerialPort + 1:
                SerialA.Write(number & 1, value);
                break;
            case SerialPort + 2:
            case SerialPort + 3:
                SerialB.Write(number & 1, value);
                break;
        }
    }

    /// <inheritdoc/>
    public byte PeekPort(byte port)
    {
        if (Board(port) is { } board) { return board.Peek(port & 1); }
        if (Disk is { } disk && AltairFloppyController.Answers(port)) { return disk.Peek(port); }
        return port switch
        {
            PrinterPort or PrinterPort + 1 => Printer?.Read(port & 1) ?? 0xFF,
            SerialPort or SerialPort + 1 => SerialA.Peek(port & 1),
            SerialPort + 2 or SerialPort + 3 => SerialB.Peek(port & 1),
            SenseSwitchPort => FrontPanel.HighSwitches,
            _ => 0xFF
        };
    }

    /// <summary>
    ///  Advances the boards one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        SerialA.Tick();
        SerialB.Tick();
        Sio?.Tick();
        Acr?.Tick();
        Printer?.Tick();
        Terminal.Tick();
        Cassette?.Tick();
        Disk?.Tick();
    }

    /// <summary>
    ///  RESET: resets the boards other than the floppy controller, and the front panel.
    /// </summary>
    internal void Reset()
    {
        ExternalClear();
        FrontPanel.Reset(stops: false);
    }

    /// <summary>
    ///  EXTERNAL CLEAR, the bus's line for the interface boards alone.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Neither it nor RESET is wired to the 88-SIO, the 88-ACR, the 88-C700 or the floppy controllers, which only the
    ///   bus's power-on clear resets, so a drive stays selected through both.
    ///  </para>
    /// </remarks>
    internal void ExternalClear()
    {
        SerialA.Reset();
        SerialB.Reset();
        Terminal.Reset();
    }

    // The 88-SIO or 88-ACR that answers a port, if either does.
    private AltairSio? Board(byte port) => Sio?.Answers(port) == true ? Sio : Acr?.Answers(port) == true ? Acr : null;

    // Out of line, to keep the common read small.
    private byte ReadCard(ushort address) => Card?.Read(address) ?? 0xFF;

    private void FitProm(ReadOnlyMemory<byte> prom, ushort address, AltairMemoryArea area)
    {
        prom.Span.CopyTo(_memory.AsSpan(address));
        _areas.AsSpan(address >> 8, prom.Length / 0x100).Fill(area);
    }
}
