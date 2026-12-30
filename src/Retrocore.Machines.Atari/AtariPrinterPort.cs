// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Atari;

/// <summary>
///  The 850 Interface Module's parallel printer port, at the command level: the serial bus's <c>P:</c>, device
///  <c>$40</c>, whose printer's file the host names.
/// </summary>
/// <remarks>
///  <para>
///   The OS sends a line in frames of 40 characters. The 850 sends each on to the printer up to an end of line
///   (<c>$9B</c>), which goes as a carriage return, and drops the blanks after it. It changes nothing else, but puts a
///   blank between two carriage returns with nothing between (850 Interface Module Technical Manual, 13, Principles of
///   Operation).
///  </para>
///  <para>
///   The printer is always on. The 850 sends a character each 280 µs, as the manual's figure 12-1 has one that is never
///   busy, or once the printer isn't busy with the last, and finishes the command when the printer has taken them all. It
///   gives up on a line that takes 30 seconds, which the manual has as error 139: a NAK, not an Error.
///  </para>
/// </remarks>
public sealed class AtariPrinterPort : IAtariSioDevice
{
    // The characters in a line's frame. The OS's double width and sideways lines are shorter, and refused.
    private const int LineLength = 40;

    // The status's first byte: the last operation done, or its command refused.
    private const byte Done = 0x80;
    private const byte Refused = 0x81;
    private const byte TimedOut = 0x84;

    // The seconds the 850 waits for the printer to take a line.
    private const byte Timeout = 30;

    // In NTSC cycles: a character to the printer, and a status.
    private const int NtscCharacterCycles = 501;
    private const int NtscStatusCycles = 500;

    // How many cycles pass between looks at a busy printer.
    private const int LookCycles = 16;

    private readonly AtariBus _bus;
    private byte _status = Done;
    private byte _mode;
    private bool _ended;

    // How many cycles the printer has run past the machine's clock, for a command that is done as it is given.
    private long _ahead;

    /// <summary>
    ///  Constructs the port.
    /// </summary>
    /// <param name="bus">The machine's bus, for the clock.</param>
    /// <param name="clockHertz">The clock, in hertz.</param>
    internal AtariPrinterPort(AtariBus bus, int clockHertz)
    {
        _bus = bus;
        Port = new(
            clockHertz,
            "The 850 Interface Module: serial bus, device $40",
            description: "Parallel printer on the 850 Interface Module")
        {
            LinesChanged = bus.Wake
        };
    }

    /// <summary>
    ///  Gets the port and what is at the end of its cable.
    /// </summary>
    public ParallelPort Port { get; }

    /// <summary>
    ///  Gets the printer, which the host sends to a file.
    /// </summary>
    public OutputDevice Device => Port.Device;

    /// <summary>
    ///  Gets whether <see cref="Tick"/> does nothing until a character is sent or a printer connected.
    /// </summary>
    internal bool IsIdle => _ahead == 0 && Port.IsIdle;

    /// <summary>
    ///  Runs the printer for a cycle, unless a command has already run it further.
    /// </summary>
    internal void Tick()
    {
        if (_ahead > 0) { _ahead--; }
        else if (!Port.IsIdle) { Port.Advance(1); }
    }

    /// <inheritdoc/>
    public byte DeviceId => 0x40;

    /// <inheritdoc/>
    byte IAtariSioDevice.FailureReply => 0x4E;

    /// <inheritdoc/>
    int? IAtariSioDevice.Accept(byte command, ushort aux)
    {
        switch (command)
        {
            case (byte)'S':
                return 0;
            case (byte)'W' when (byte)aux is not ((byte)'D' or (byte)'S'):
                return LineLength;
            default:
                _status = Refused;
                return null;
        }
    }

    /// <inheritdoc/>
    (bool Success, byte[] Data, int Cycles) IAtariSioDevice.Execute(byte command, ushort aux, ReadOnlySpan<byte> data, long cycle)
    {
        if (command == (byte)'S')
        {
            byte status = _status;
            _status = Done;
            return (true, [status, _mode, Timeout, 0], (int)_bus.FromNtscCycles(NtscStatusCycles));
        }

        long spent = 0;
        long limit = Timeout * Port.TicksPerSecond;
        foreach (byte value in data)
        {
            if (value == 0x9B)
            {
                if (_ended) { Send((byte)' '); }
                Send((byte)'\r');
                _ended = true;
                break;
            }

            Send(value);
            _ended = false;
        }

        bool isDone = spent < limit;
        _status = isDone ? Done : TimedOut;
        _mode = (byte)aux;
        return (isDone, [], (int)spent);

        void Send(byte value)
        {
            if (spent >= limit)
            {
                return;
            }

            Port.Strobe(value);
            Run(_bus.FromNtscCycles(NtscCharacterCycles));
            while ((Port.Lines & PrinterLines.Busy) != 0 && spent < limit) { Run(LookCycles); }
        }

        void Run(long cycles)
        {
            Port.Advance(cycles);
            spent += cycles;
            _ahead += cycles;
        }
    }
}
