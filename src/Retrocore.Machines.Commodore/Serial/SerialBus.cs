// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  The Commodore serial bus between a VIC-20, 64 or 128 and its drives and printers: ATN, CLK, DATA and SRQ, each
///  open collector, low while any device pulls it low.
/// </summary>
/// <remarks>
///  <para>
///   The lines are active low, so a released line reads high. The computer pulls ATN to send a command byte; every
///   device answers by pulling DATA. A talker sends each byte a bit at a time on DATA, clocked by CLK, and the
///   listener holds DATA low between bytes until it is ready for the next.
///  </para>
/// </remarks>
public sealed class SerialBus
{
    private readonly List<SerialPort> _ports = [];
    private SerialLines _low;

    // The lines before their last change, and when that change came, for a read made before it (Sampled).
    private SerialLines _before;
    private long _changedAt = long.MinValue;

    /// <summary>
    ///  Connects a device.
    /// </summary>
    /// <returns>The device's port, all lines released.</returns>
    public SerialPort Attach()
    {
        SerialPort port = new(this);
        _ports.Add(port);
        return port;
    }

    /// <summary>
    ///  Disconnects a device, releasing whatever it held low.
    /// </summary>
    /// <param name="port">Its port.</param>
    public void Detach(SerialPort port)
    {
        if (_ports.Remove(port))
        {
            port.Disconnect();
            Update();
        }
    }

    /// <summary>
    ///  Gets the lines some device pulls low.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Devices read the lines far more often than they change them, so the bus keeps their combination, made again
    ///   whenever a port's lines change or a port leaves.
    ///  </para>
    /// </remarks>
    public SerialLines Low => _low;

    /// <summary>
    ///  Combines the ports' lines again, after one changed or left.
    /// </summary>
    internal void Update()
    {
        SerialLines low = SerialLines.None;
        foreach (SerialPort port in _ports) { low |= port.Low; }
        if (low == _low)
        {
            return;
        }

        // Several pulls in one access are one change, from the lines as they were before it.
        if (_changedAt != Time)
        {
            _before = _low;
            _changedAt = Time;
        }

        _low = low;
    }

    /// <summary>
    ///  Gets or sets when the device now running makes its access, which stamps the changes it makes to the lines, on
    ///  a clock the machine keeps for all the processors on the bus.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A machine that leaves it alone, as the VIC-20 does, has every read see the lines as they are now.
    ///  </para>
    /// </remarks>
    public long Time { get; set; }

    /// <summary>
    ///  Gets or sets when the device now running samples the lines through its port, on the same clock: a 6502 family
    ///  chip samples its pins in the middle of its cycle, half a cycle before the end, when a write lands.
    /// </summary>
    public long ReadTime { get; set; } = long.MaxValue;

    /// <summary>
    ///  Gets the lines some device pulls low as the device now running samples them at <see cref="ReadTime"/>: as
    ///  they were before their last change, if that came later.
    /// </summary>
    public SerialLines Sampled => ReadTime >= _changedAt ? _low : _before;

    /// <summary>
    ///  Moves the clock back, keeping the times it stamped in step, before its count grows too large.
    /// </summary>
    /// <param name="amount">How far.</param>
    public void Rebase(long amount)
    {
        Time -= amount;
        if (ReadTime != long.MaxValue)
        {
            ReadTime -= amount;
        }

        if (_changedAt != long.MinValue)
        {
            _changedAt -= amount;
        }
    }

    /// <summary>
    ///  Gets whether a line is high, released by every device.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>Its level.</returns>
    public bool High(SerialLines line) => (Low & line) == 0;
}
