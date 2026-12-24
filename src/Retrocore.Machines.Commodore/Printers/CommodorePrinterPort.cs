// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  A printer's end of the serial bus: it listens for its device number, and gives the printer what it is sent.
/// </summary>
/// <remarks>
///  <para>
///   The protocol is that of the <i>Commodore 64 Programmer's Reference Guide</i> (1982), chapter 6, "The serial bus",
///   and its timing charts. A device answers ATN by pulling DATA, within 1,000 microseconds. For each byte the talker
///   lets CLK go when it is ready, and the listener DATA. If CLK stays high for 200 microseconds after that, the byte
///   is the last one, which the listener acknowledges by pulling DATA for 60. Then come eight bits, the lowest first,
///   each valid on DATA as CLK goes high, and the listener pulls DATA to say that it has them.
///  </para>
///  <para>
///   A printer whose buffer is full doesn't let DATA go until there is room, and the computer waits. Commands, sent
///   under ATN, are always taken. A printer never talks, and lets the bus go when it is told to.
///  </para>
///  <para>
///   Once a command calls another device, the printer lets go of the bus until ATN ends. The manuals don't say whether
///   it does. If it acknowledged the secondary address too, a computer would take a device that isn't there for one
///   that is, and a 128 with a printer and no drive, which looks for a disk to start from at power-on, would wait for
///   the drive to talk forever.
///  </para>
///  <para>
///   Commands to open and close a file by name are passed over, with the name: a printer has no files.
///  </para>
/// </remarks>
public sealed partial class CommodorePrinterPort
{
    private const int EndTime = 200;
    private const int EndPulse = 60;

    // How long the call of another device is acknowledged. The kernals look at once, and send no more for 1,000.
    private const int PassTime = 500;

    private readonly SerialBus _bus;
    private Phase _phase;
    private int _time;
    private int _bits;
    private int _byte;
    private bool _hasAttention;
    private bool _listens;
    private bool _isNamed;
    private int? _address;

    /// <summary>
    ///  Connects a printer to a bus.
    /// </summary>
    /// <param name="printer">The printer.</param>
    /// <param name="bus">The bus.</param>
    /// <param name="address">Its device number, 4 or 5, as its switch or jumper sets it.</param>
    public CommodorePrinterPort(CommodorePrinter printer, SerialBus bus, int address = 4)
    {
        ArgumentNullException.ThrowIfNull(printer);
        ArgumentNullException.ThrowIfNull(bus);
        ArgumentOutOfRangeException.ThrowIfLessThan(address, 4);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, 5);
        Printer = printer;
        Address = address;
        _bus = bus;
        Port = bus.Attach();
    }

    /// <summary>
    ///  Gets the printer.
    /// </summary>
    public CommodorePrinter Printer { get; }

    /// <summary>
    ///  Gets the device number.
    /// </summary>
    public int Address { get; }

    /// <summary>
    ///  Gets the connection to the bus.
    /// </summary>
    public SerialPort Port { get; }

    /// <summary>
    ///  Resets the port and the printer, as the bus's RESET line does.
    /// </summary>
    public void Reset()
    {
        Printer.Reset();
        _phase = Phase.Idle;
        _hasAttention = false;
        _listens = false;
        _address = null;
        Port.Low = SerialLines.None;
    }

    /// <summary>
    ///  Runs the printer one microsecond.
    /// </summary>
    public void StepCycle()
    {
        Printer.StepCycle();
        SerialLines low = _bus.SampledBy(Port);
        bool hasAttention = (low & SerialLines.Atn) != 0;
        if (hasAttention != _hasAttention)
        {
            _hasAttention = hasAttention;
            if (hasAttention)
            {
                Port.Pull(SerialLines.Data, low: true);
                _phase = Phase.Attention;
            }
            else if (_listens)
            {
                // Without a secondary address, it is 0.
                if (!_isNamed) { Printer.Select(_address ?? 0); }
                Hold();
            }
            else
            {
                Port.Pull(SerialLines.Data, low: false);
                _phase = Phase.Idle;
            }
        }

        if (_phase == Phase.Idle)
        {
            return;
        }

        bool isClockLow = (low & SerialLines.Clock) != 0;
        switch (_phase)
        {
            case Phase.Attention:
                if (isClockLow) { _phase = Phase.Hold; }
                break;
            case Phase.Hold:
                if (!isClockLow && (_hasAttention || Printer.IsReady))
                {
                    Port.Pull(SerialLines.Data, low: false);
                    Start(Phase.Ready);
                }

                break;
            case Phase.Ready:
                if (isClockLow)
                {
                    _bits = 0;
                    _phase = Phase.BitLow;
                }
                else if (++_time == EndTime)
                {
                    Port.Pull(SerialLines.Data, low: true);
                    Start(Phase.End);
                }

                break;
            case Phase.End:
                if (++_time == EndPulse) { Port.Pull(SerialLines.Data, low: false); }
                if (_time >= EndPulse && isClockLow)
                {
                    _bits = 0;
                    _phase = Phase.BitLow;
                }

                break;
            case Phase.Pass:
                if (++_time == PassTime)
                {
                    Port.Pull(SerialLines.Data, low: false);
                    _phase = Phase.Idle;
                }

                break;
            case Phase.BitLow:
                if (!isClockLow)
                {
                    _byte = (_byte >> 1) | ((low & SerialLines.Data) == 0 ? 0x80 : 0);
                    _bits++;
                    _phase = Phase.BitHigh;
                }

                break;
            case Phase.BitHigh:
                if (isClockLow)
                {
                    if (_bits < 8)
                    {
                        _phase = Phase.BitLow;
                    }
                    else
                    {
                        Hold();
                        Take((byte)_byte);
                    }
                }

                break;
        }
    }

    private void Start(Phase phase)
    {
        _phase = phase;
        _time = 0;
    }

    private void Hold()
    {
        Port.Pull(SerialLines.Data, low: true);
        _phase = Phase.Hold;
    }

    private void Take(byte value)
    {
        if (!_hasAttention)
        {
            if (!_isNamed) { Printer.Receive(value); }
            return;
        }

        // $20 and $3F listen and unlisten, $40 and $5F talk and untalk, $60 a secondary address, and $E0 and $F0 one of
        // a file to close or open.
        switch (value & 0xE0)
        {
            case 0x20:
                _listens = (value & 0x1F) == Address;
                _isNamed = false;
                _address = null;
                PassOver(value);
                break;
            case 0x40:
                if ((value & 0x1F) == Address) { _listens = false; }
                PassOver(value);
                break;
            case 0x60:
                _address = value & 0x1F;
                break;
            case 0xE0:
                _isNamed = true;
                break;
        }
    }

    // Leaves what follows the call of another device to that one. $3F and $5F call none.
    private void PassOver(byte value)
    {
        int address = value & 0x1F;
        if (address != 0x1F && address != Address) { Start(Phase.Pass); }
    }
}
