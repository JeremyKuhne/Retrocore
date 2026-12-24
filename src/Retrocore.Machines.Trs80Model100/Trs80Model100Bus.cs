// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  The Model 100's memory and I/O: the main ROM or the option ROM at $0000-$7FFF, RAM down from $FFFF, and the
///  ports of the 81C55, the UART, the keyboard, the clock and the LCD.
/// </summary>
/// <remarks>
///  <para>
///   Each device answers a block of 16 ports, decoded from the high four bits (Covington's <i>System Map</i>, which
///   gives the port bits used here, with MAME's <c>kyocera.cpp</c>):
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$A0</c>: the modem's controls (written): bit 0 the phone relay, bit 1 the modem's enable.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$B0</c>: the 81C55, by the low three bits. Port A strobes keyboard columns 0-7, selects LCD drivers 0-7, and
///     drives the clock's C0-C2 (bits 0-2), CLK (bit 3) and DATA IN (bit 4). Port B: bit 0 strobes column 8 and selects
///     driver 8, bit 1 selects driver 9, bit 2 picks the beeper's source, bit 3 puts the UART on the modem, bit 4 turns
///     the power off, bit 5 is the beeper's level, and bits 6 and 7 are RS-232 DTR and RTS, active low. Port C reads
///     the clock's DATA OUT (bit 0), the printer's BUSY low and high (bits 1 and 2), the bar-code wand (bit 3), and
///     RS-232 CTS and DSR, active low (bits 4 and 5), asserted while the Portable Disk Drive is plugged in
///     and the UART is off the modem.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$C0</c>: the IM6402 UART's data.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$D0</c>: the UART's word format (written) and status (read): bit 0 carrier, bits 1-3 overrun, framing and
///     parity errors, bit 4 transmit buffer empty, bit 5 RP, bit 6 +5V, bit 7 power good (the low-power signal, active
///     low).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$E0</c>: the keyboard's rows (read); written, bit 0 selects the option ROM, bit 1 is the printer's STROBE
///     (set to strobe, inverted to the connector's active-low line), bit 2 the clock's STB, bit 3 the cassette's
///     motor.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$F0</c>: the LCD drivers selected by ports A and B: even ports instructions and status, odd ports display
///     data.
///    </description>
///   </item>
///  </list>
///  <para>
///   Other ports read $FF. The UART is the serial port (<see cref="Serial"/>), whose received data drives RST 6.5;
///   its status reads its overrun, framing and parity errors and its transmitter's empty buffer, no carrier, as the
///   modem has no line, and bits 5 to 7 (RP, +5V and power good) high, as MAME's driver has them. What is printed
///   goes to <see cref="PrinterPort"/>: the byte on the 81C55's port A is taken as STROBE goes active, port $E0 bit 1
///   rising. Port C bit 1 (the manual's BUSY low) is high while the printer is on line, which a Centronics printer's SLCT says, and
///   BUSY (bit 2) while it can't take a character (Technical Reference Manual, "Printer Interface").
///  </para>
///  <para>
///   The buzzer follows port B bit 5 while bit 2 is set; with bit 2 clear, it follows the 81C55's timer output while
///   bit 5 is set, and keeps its level while bit 5 is clear, as MAME's driver has it. BASIC's <c>BEEP</c> and
///   <c>SOUND</c> use the timer.
///  </para>
/// </remarks>
public sealed partial class Trs80Model100Bus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    private readonly byte[] _rom;
    private readonly byte[]? _option;
    private readonly byte[] _ram = new byte[0x8000];
    private readonly int _ramStart;
    private int _select;
    private byte _control;

    /// <summary>
    ///  Builds the bus.
    /// </summary>
    /// <param name="configuration">The RAM fitted and the clock's start.</param>
    /// <param name="roms">The ROMs.</param>
    internal Trs80Model100Bus(Trs80Model100Configuration configuration, Trs80Model100Roms roms)
    {
        _rom = roms.Main.ToArray();
        _option = roms.Option.IsEmpty ? null : roms.Option.ToArray();
        _ramStart = 0x10000 - configuration.RamKilobytes * 1024;
        Clock = new(Trs80Model100Timing.ClockHertz);
        Clock.SetTime(configuration.StartTime ?? DateTime.Now);
        Pio.PortAWritten = PortAWritten;
        Pio.PortBWritten = PortBWritten;
        Pio.TimerOutputChanged = TimerOutputChanged;
        CassetteDrive = new(Cassette);
        Serial = new(Pio);
    }

    /// <summary>
    ///  Gets the serial port: the UART, on the RS-232 connector or the modem.
    /// </summary>
    public Trs80Model100Serial Serial { get; }

    /// <summary>
    ///  Gets the printer port.
    /// </summary>
    public ParallelPort PrinterPort { get; } =
        new(Trs80Model100Timing.ClockHertz, "the 81C55's port A, with STROBE on port $E0 bit 1");

    /// <summary>
    ///  Gets the printer.
    /// </summary>
    public OutputDevice Printer => PrinterPort.Device;

    /// <summary>
    ///  Gets the cassette port.
    /// </summary>
    public Trs80Model100Cassette Cassette { get; } = new();

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public Trs80Model100CassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets the sound output.
    /// </summary>
    public Trs80Model100Audio Audio { get; } = new();

    /// <summary>
    ///  Gets the buzzer's level.
    /// </summary>
    public bool Speaker { get; private set; }

    /// <summary>
    ///  Gets the 81C55.
    /// </summary>
    public Pio8155 Pio { get; } = new();

    /// <summary>
    ///  Gets the uPD1990AC clock.
    /// </summary>
    public Rtc1990 Clock { get; }

    /// <summary>
    ///  Gets the LCD.
    /// </summary>
    public Trs80Model100Lcd Lcd { get; } = new();

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public Trs80Model100Keyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets whether port $E0 bit 0 has the option ROM in place of the main ROM.
    /// </summary>
    public bool OptionRomSelected => (_control & 1) != 0;

    /// <summary>
    ///  Gets whether the cassette's motor is on, from port $E0 bit 3.
    /// </summary>
    public bool CassetteMotor => (_control & 8) != 0;

    /// <summary>
    ///  Gets the last value written to the modem's port, $A0.
    /// </summary>
    public byte ModemControl { get; private set; }

    /// <summary>
    ///  Gets or sets what is told when software turns the power off with port B bit 4.
    /// </summary>
    internal Action? PowerOff { get; set; }

    /// <summary>
    ///  Gets the address the RAM starts at.
    /// </summary>
    public int RamStart => _ramStart;

    /// <summary>
    ///  Gets the RAM, $8000-$FFFF, of which the part from <see cref="RamStart"/> is fitted.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (address < 0x8000)
        {
            if (!OptionRomSelected) { return _rom[address]; }
            return _option is not null && address < _option.Length ? _option[address] : (byte)0xFF;
        }

        return address >= _ramStart ? _ram[address - 0x8000] : (byte)0xFF;
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address >= _ramStart) { _ram[address - 0x8000] = value; }
    }

    /// <summary>
    ///  Reads memory without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    public byte Peek(ushort address) => Read(address);

    /// <summary>
    ///  Gets what backs an address now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public Trs80Model100MemoryArea Area(ushort address)
    {
        if (address >= 0x8000)
        {
            return address >= _ramStart ? Trs80Model100MemoryArea.Ram : Trs80Model100MemoryArea.None;
        }

        if (!OptionRomSelected) { return Trs80Model100MemoryArea.Rom; }
        return _option is not null && address < _option.Length ? Trs80Model100MemoryArea.OptionRom : Trs80Model100MemoryArea.None;
    }

    /// <inheritdoc/>
    public byte In(ushort port) => Input((byte)port, peek: false);

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte number = (byte)port;
        switch (number >> 4)
        {
            case 0xA:
                ModemControl = value;
                break;
            case 0xB:
                Pio.Write(number & 7, value);
                break;
            case 0xC:
                Serial.Uart.WriteData(value);
                break;
            case 0xD:
                Serial.Uart.WriteControl(value);
                break;
            case 0xE:
                // STROBE going active takes the byte on port A.
                if ((value & ~_control & 2) != 0) { PrinterPort.Strobe(Pio.PortA); }
                _control = value;
                Clock.SetStrobe((value & 4) != 0);
                break;
            case 0xF:
                Lcd.Write(_select, (number & 1) != 0, value);
                break;
        }
    }

    /// <summary>
    ///  Reads a port without side effects, as the debugger shows it.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The value an <c>IN</c> would read.</returns>
    public byte PeekPort(byte port) => Input(port, peek: true);

    /// <summary>
    ///  Advances the devices one CPU cycle.
    /// </summary>
    /// <param name="poweredOff">Whether the machine is off, which holds the RS-232 line as not ready.</param>
    internal void Tick(bool poweredOff)
    {
        Pio.Tick();
        Clock.Tick();
        Keyboard.Tick();
        PrinterPort.Advance(1);
        Serial.Tick(poweredOff);
        Audio.Tick(Speaker);
    }

    /// <summary>
    ///  Resets the devices, as power-on does: the 81C55's command clears, the option ROM is deselected, the UART
    ///  empties, and the LCD drivers turn their displays off. RAM and the clock keep running.
    /// </summary>
    internal void Reset()
    {
        Pio.Reset();
        Serial.Uart.Reset();
        Serial.ClearFromDrive();
        Lcd.Reset();
        _control = 0;
        Clock.SetStrobe(strobe: false);
    }

    private byte Input(byte port, bool peek)
    {
        switch (port >> 4)
        {
            case 0xB:
                if ((port & 7) == 3) { Pio.PortCInput = PortC; }
                return peek ? Pio.Peek(port & 7) : Pio.Read(port & 7);
            case 0xC:
                return peek ? Serial.Uart.ReceiveData : Serial.Uart.ReadData();
            case 0xD:
                // The UART's errors and empty transmit buffer; no carrier, and RP, +5V and power good high.
                return (byte)((Serial.Uart.Status & 0x1E) | 0xE0);
            case 0xE:
                return Keyboard.Read(_select);
            case 0xF:
                return Lcd.Read(_select, (port & 1) != 0, peek);
            default:
                return 0xFF;
        }
    }

    // Port C's inputs: the clock's DATA OUT, the printer on line and busy, no wand, and RS-232 CTS and DSR (active low),
    // which the Portable Disk Drive's cable asserts while it is plugged in and the UART is not on the modem, and
    // nothing else does.
    private byte PortC
    {
        get
        {
            PrinterLines lines = PrinterPort.Lines;
            int value = Clock.DataOut ? 0x01 : 0;
            if ((lines & PrinterLines.Selected) != 0) { value |= 0x02; }
            if ((lines & PrinterLines.Busy) != 0) { value |= 0x04; }
            if (!Serial.DiskDrive.Connected || Serial.OnModem) { value |= 0x30; }
            return (byte)value;
        }
    }

    private void PortAWritten(byte value)
    {
        _select = (_select & 0x300) | value;
        Clock.SetInputs(value & 7, (value & 8) != 0, (value & 0x10) != 0);
    }

    // The timer's output clocks the UART, and with port B bit 2 clear and bit 5 set it is the buzzer's.
    private void TimerOutputChanged(bool level)
    {
        // The timer's output going high on a stop command is not a clock.
        if (level && Pio.TimerRunning) { Serial.Uart.Clock(); }
        if ((Pio.PortB & 0x24) == 0x20) { Speaker = level; }
    }

    private void PortBWritten(byte value)
    {
        _select = (_select & 0xFF) | ((value & 3) << 8);
        if ((value & 0x04) != 0) { Speaker = (value & 0x20) != 0; }
        if ((value & 0x10) != 0) { PowerOff?.Invoke(); }
    }
}
