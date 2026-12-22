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
///   The printer is always on, and takes a character each 280 µs, as the manual's figure 12-1 has one that is never
///   busy.
///  </para>
/// </remarks>
public sealed class AtariPrinterPort : IAtariSioDevice
{
    // The characters in a line's frame. The 820's double width and sideways lines are shorter, and refused.
    private const int LineLength = 40;

    // The status's first byte: the last operation done, or its command refused.
    private const byte Done = 0x80;
    private const byte Refused = 0x81;

    // The seconds the 850 waits for the printer to take a line.
    private const byte Timeout = 30;

    // In NTSC cycles: a character to the printer, and a status.
    private const int NtscCharacterCycles = 501;
    private const int NtscStatusCycles = 500;

    private readonly AtariBus _bus;
    private byte _status = Done;
    private byte _mode;
    private bool _ended;

    /// <summary>
    ///  Constructs the port.
    /// </summary>
    /// <param name="bus">The machine's bus, for the clock.</param>
    internal AtariPrinterPort(AtariBus bus) => _bus = bus;

    /// <summary>
    ///  Gets the printer, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.Printer(
        "Parallel printer on the 850 Interface Module",
        "Serial bus, device $40");

    /// <inheritdoc/>
    public byte DeviceId => 0x40;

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

        int sent = 0;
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

        _status = Done;
        _mode = (byte)aux;
        return (true, [], (int)_bus.FromNtscCycles(sent * NtscCharacterCycles));

        void Send(byte value)
        {
            Device.Send(value);
            sent++;
        }
    }
}
