// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  The Model 100's serial port: the IM6402 UART, clocked by the 81C55's timer, on the RS-232 connector or the modem
///  as port B bit 3 chooses.
/// </summary>
/// <remarks>
///  <para>
///   The UART's 16x clock is the timer's output (TO), as the <i>Technical Reference Manual</i> gives it; the ROM sets
///   the timer's count to a sixteenth of the bit's length in CPU cycles (8 for 19,200 baud, 512 for 300). With port B
///   bit 3 low the UART is on the RS-232 connector: what it sends goes to <see cref="Device"/>, whose file the host
///   names with Record, and to <see cref="Transmitted"/>, and the other end of the line delivers characters with
///   <see cref="Receive"/>, as <see cref="Sender"/> does with the host's. The other end sends as a line with flow
///   control does: once RTS (port B bit 7, active low) has been asserted, with the UART on the connector and the timer
///   running and the machine on, for a character's time, and then each once the last has been read, holding them from
///   an XOFF the machine sends until its XON, as a terminal with XON/XOFF flow control does. A closed line (RTS off,
///   the modem selected, the timer stopped or the power off) forgets an XOFF, so with the ROM's XON/XOFF off, a 0x13 a
///   program sends holds the host's characters until a 0x11 or the port's close. So the ROM's <c>INZCOM</c>, which
///   asserts RTS and selects the connector just before it sets the UART's format, sets it before the first character
///   arrives. With bit 3 high the UART is on the modem, which has no telephone line here: what it sends is lost,
///   nothing arrives, and there is never a carrier.
///  </para>
///  <para>
///   With a disk or folder in the Portable Disk Drive (<see cref="DiskDrive"/>), the drive is the connector's other
///   end: it takes what the UART sends, which the serial device still records, and its answers go to the UART at the
///   line's rate, whether or not the UART has read the last, as a drive sends them: TS-DOS does not read the drive's
///   answers to its probe for DeskLink's extensions, which the drive's next answers overrun. While it is plugged in,
///   the host's characters wait, and since its requests are binary, the machine's XON and XOFF among them do not hold
///   the line. What it sends while the machine is off, the UART is on the modem or the timer is stopped is lost, as
///   is what it has not yet sent when the machine is reset or the disk changes.
///  </para>
/// </remarks>
public sealed class Trs80Model100Serial : ISerialLine
{
    private const byte Xon = 0x11;
    private const byte Xoff = 0x13;
    private readonly Pio8155 _pio;

    // CPU cycles the line has been ready to send, up to a character's time.
    private int _ready;

    // Whether the machine's last XON or XOFF on the line was XOFF.
    private bool _stopped;

    // What the disk drive has sent and the line has not yet delivered, and the CPU cycles until the next can go.
    private readonly Queue<byte> _fromDrive = new();
    private int _driveWait;

    /// <summary>
    ///  Builds the port.
    /// </summary>
    /// <param name="pio">The 81C55, whose timer clocks the UART and whose port B bit 3 picks the modem.</param>
    internal Trs80Model100Serial(Pio8155 pio)
    {
        _pio = pio;
        Uart.Transmitted = Send;
        Sender = new(this);
        Device.Input = Sender;
        DiskDrive.Drive.Output = _fromDrive.Enqueue;
        DiskDrive.MediaChanged = ClearFromDrive;
    }

    /// <summary>
    ///  Gets the Portable Disk Drive, on the RS-232 connector while it holds a disk or folder.
    /// </summary>
    public Trs80Model100DiskDrive DiskDrive { get; } = new();

    /// <summary>
    ///  Gets the UART.
    /// </summary>
    public Uart6402 Uart { get; } = new();

    /// <summary>
    ///  Gets the RS-232 port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "RS-232 port",
        "RS-232C serial port",
        "IM6402 UART at ports $C0 and $D0");

    /// <summary>
    ///  Gets the far end of the RS-232 line, which sends the host's characters to the UART at its rate, each once the
    ///  last has been read, as a line with flow control would.
    /// </summary>
    public SerialSender Sender { get; }

    /// <summary>
    ///  Gets whether port B bit 3 puts the UART on the modem rather than the RS-232 connector.
    /// </summary>
    public bool OnModem => (_pio.PortB & 0x08) != 0;

    /// <summary>
    ///  Gets whether port B bit 7 asserts RTS, active low.
    /// </summary>
    public bool RequestToSend => (_pio.PortB & 0x80) == 0;

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the CPU cycles one character takes: the UART's 16x clocks for its format, each the timer's count.
    /// </summary>
    public int CyclesPerCharacter => Uart.ClocksPerCharacter * _pio.TimerCount;

    /// <summary>
    ///  Gets whether the far end may send: the line has been ready (the UART on the RS-232 connector, RTS asserted
    ///  and the timer clocking it) for a character's time, the UART's receive buffer is empty, and the disk drive,
    ///  which takes the connector while it holds a disk or folder, does not.
    /// </summary>
    public bool CanReceive => _ready >= CyclesPerCharacter && !_stopped && !Uart.HasData && !DiskDrive.Connected;

    /// <summary>
    ///  Gets or sets whether the far end holds its characters because the machine sent XOFF and not yet XON, which the
    ///  bus's state keeps.
    /// </summary>
    internal bool Stopped
    {
        get => _stopped;
        set => _stopped = value;
    }

    /// <summary>
    ///  Gets or sets the CPU cycles the line has been ready, which the bus's state keeps.
    /// </summary>
    internal int Ready
    {
        get => _ready;
        set => _ready = value;
    }

    /// <summary>
    ///  Gets or sets what the disk drive has sent and the line has not yet delivered, which the bus's state keeps.
    /// </summary>
    internal byte[] FromDriveQueue
    {
        get => [.. _fromDrive];
        set
        {
            _fromDrive.Clear();
            foreach (byte b in value) { _fromDrive.Enqueue(b); }
        }
    }

    /// <summary>
    ///  Gets or sets the CPU cycles until the line can deliver the drive's next character, which the bus's state keeps.
    /// </summary>
    internal int DriveWait
    {
        get => _driveWait;
        set => _driveWait = value;
    }

    /// <summary>
    ///  Forgets what the disk drive has sent and the line has not yet delivered, as a reset or a change of disk does.
    /// </summary>
    internal void ClearFromDrive()
    {
        _fromDrive.Clear();
        _driveWait = 0;
    }

    /// <summary>
    ///  Delivers a character from the RS-232 line to the UART; while it is on the modem, which the sender waits out,
    ///  the character is lost.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        if (!OnModem) { Uart.Receive(value); }
    }

    /// <summary>
    ///  Advances the far end of the line one CPU cycle.
    /// </summary>
    /// <param name="poweredOff">Whether the machine is off, which holds the line as not ready.</param>
    internal void Tick(bool poweredOff)
    {
        if (poweredOff || OnModem || !RequestToSend || !_pio.TimerRunning)
        {
            // A closed line forgets an XOFF: the next to open it starts afresh.
            _ready = 0;
            _stopped = false;
        }
        else if (_ready < CyclesPerCharacter)
        {
            _ready++;
        }

        Sender.Advance(1);
        DiskDrive.Tick();
        FromDrive(poweredOff);
    }

    // The drive sends at the line's rate whether or not the UART has read the last character, as a drive does; one the
    // UART has not read is overrun. What it sends while the machine is off, the UART is on the modem or the timer has
    // stopped clocking it is lost.
    private void FromDrive(bool poweredOff)
    {
        if (!DiskDrive.Connected || poweredOff || OnModem || !_pio.TimerRunning)
        {
            if (_fromDrive.Count != 0 || _driveWait != 0)
            {
                ClearFromDrive();
            }

            return;
        }

        if (_driveWait > 0) { _driveWait--; }
        if (_driveWait > 0 || _fromDrive.Count == 0) { return; }
        Uart.Receive(_fromDrive.Dequeue());
        _driveWait = CyclesPerCharacter;
    }

    private void Send(byte value)
    {
        if (OnModem) { return; }
        Device.Send(value);
        Transmitted?.Invoke(value);
        if (DiskDrive.Connected)
        {
            // The drive's requests are binary, so an XON or XOFF among them is data, not flow control.
            DiskDrive.Drive.Receive(value);
            return;
        }

        if (value is Xoff or Xon) { _stopped = value == Xoff; }
    }
}
