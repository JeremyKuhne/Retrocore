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

    // The last few changes, newest at _newest: when each came, and the lines just before it, so a read made before
    // them sees the lines as they were (SampledBy). Within half a cycle of either processor at most one change from
    // the 64 and one from the drives' access come, so four is room to spare; a read older than all four would see
    // the lines as they were before the oldest.
    private const int History = 4;
    private readonly long[] _changedAt = [long.MinValue, long.MinValue, long.MinValue, long.MinValue];
    private readonly SerialLines[] _before = new SerialLines[History];
    private int _newest;

    /// <summary>
    ///  Connects a device.
    /// </summary>
    /// <param name="answersAtn">
    ///  Whether the device answers ATN in hardware, through a gate the bus works out
    ///  (<see cref="SerialPort.AnswersAtn"/>).
    /// </param>
    /// <returns>The device's port, all lines released and ATNA clear.</returns>
    public SerialPort Attach(bool answersAtn = false)
    {
        SerialPort port = new(this, answersAtn);
        _ports.Add(port);
        if (answersAtn)
        {
            // With ATNA clear, the gate answers ATN if it is already held.
            Update();
        }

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
    ///   whenever a port's lines or ATNA change or a port leaves.
    ///  </para>
    ///  <para>
    ///   It includes the pulls of the drives' ATN acknowledge gates, worked out from ATN in the same change, so a
    ///   gate's answer to ATN is stamped with the access that changed ATN.
    ///  </para>
    /// </remarks>
    public SerialLines Low => _low;

    /// <summary>
    ///  Combines the ports' lines again, with the ATN acknowledge gates' answers, after one changed or left.
    /// </summary>
    internal void Update()
    {
        SerialLines low = SerialLines.None;
        foreach (SerialPort port in _ports) { low |= port.Low; }

        // The gates aren't clocked: each follows ATN as it is now, pulling DATA while its ATNA differs from whether ATN
        // is held.
        if ((low & SerialLines.Data) == 0)
        {
            bool atn = (low & SerialLines.Atn) != 0;
            foreach (SerialPort port in _ports)
            {
                if (port.AnswersAtn && port.AtnAcknowledge != atn)
                {
                    low |= SerialLines.Data;
                    break;
                }
            }
        }

        if (low == _low)
        {
            return;
        }

        // Several pulls in one access are one change, from the lines as they were before it.
        if (_changedAt[_newest] != Time)
        {
            _newest = (_newest + 1) % History;
            _before[_newest] = _low;
            _changedAt[_newest] = Time;
        }

        _low = low;
    }

    /// <summary>
    ///  Gets or sets when the device now running makes its access, which stamps the changes it makes to the lines, on
    ///  a clock the machine keeps for all the processors on the bus.
    /// </summary>
    public long Time { get; set; }

    /// <summary>
    ///  Gets or sets when the device now running samples the lines through its port, on the same clock: a 6502 family
    ///  chip samples its pins in the middle of its cycle, half a cycle before the end, when a write lands.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A machine that leaves it alone, as the VIC-20 does, has every read see the lines as they are now.
    ///  </para>
    /// </remarks>
    public long ReadTime { get; set; } = long.MaxValue;

    /// <summary>
    ///  Gets the lines some device pulls low as a device samples them through its port at <see cref="ReadTime"/>: as
    ///  they were before the changes stamped after it, with its own port's pulls, which its pins drive, as they are.
    ///  Its ATN acknowledge gate isn't its pins: the gate's answer is on the bus from when ATN or ATNA changed.
    /// </summary>
    /// <param name="port">The sampling device's port.</param>
    /// <returns>The lines low.</returns>
    public SerialLines SampledBy(SerialPort port)
    {
        SerialLines lines = _low;
        int change = _newest;
        for (int count = 0; count < History && _changedAt[change] > ReadTime; count++)
        {
            lines = _before[change];
            change = (change + History - 1) % History;
        }

        return lines | port.Low;
    }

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

        // Changes too old to matter stay as old as can be.
        for (int change = 0; change < History; change++)
        {
            _changedAt[change] = _changedAt[change] < long.MinValue + amount
                ? long.MinValue
                : _changedAt[change] - amount;
        }
    }

    /// <summary>
    ///  Gets whether a line is high, released by every device.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>Its level.</returns>
    public bool High(SerialLines line) => (Low & line) == 0;
}
