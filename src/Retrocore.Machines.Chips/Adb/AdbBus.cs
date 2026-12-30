// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The Apple Desktop Bus's data line: one wire that the host and every device can pull low, and that is high while
///  none does.
/// </summary>
/// <remarks>
///  From the "Apple Desktop Bus" chapters of the <em>Apple IIGS Hardware Reference</em>, second edition (1989), and
///  the <em>Guide to the Macintosh Family Hardware</em>, second edition (1990).
/// </remarks>
public sealed class AdbBus
{
    private readonly double _ticksPerMicrosecond;
    private readonly List<AdbDevice> _devices = [];

    // When the line can next change or a device next act, unless the host moves the line.
    private ulong _next;

    /// <summary>
    ///  Creates the line, high, with no device on it.
    /// </summary>
    /// <param name="ticksPerMicrosecond">How fast the time given to <see cref="Run"/> counts.</param>
    public AdbBus(double ticksPerMicrosecond)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(ticksPerMicrosecond);
        _ticksPerMicrosecond = ticksPerMicrosecond;
    }

    /// <summary>
    ///  Gets or sets whether the host pulls the line low.
    /// </summary>
    public bool HostPullsLow
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            _next = 0;
        }
    }

    /// <summary>
    ///  Gets whether the line is high, as of the last <see cref="Run"/>.
    /// </summary>
    public bool Line { get; private set; } = true;

    /// <summary>
    ///  Gets the devices on the bus.
    /// </summary>
    public IReadOnlyList<AdbDevice> Devices => _devices;

    /// <summary>
    ///  Connects a device, which powers it up.
    /// </summary>
    /// <param name="device">The device.</param>
    public void Connect(AdbDevice device)
    {
        ArgumentNullException.ThrowIfNull(device);
        device.PowerUp(_ticksPerMicrosecond, _devices.Count);
        _devices.Add(device);
        _next = 0;
    }

    /// <summary>
    ///  Takes the state of the line and the devices of another bus, which has the same kinds of device in the same order.
    ///  Its keys aren't copied, so both buses' keyboards must be quiet (<see cref="AdbKeyboard.IsQuiet"/>).
    /// </summary>
    /// <param name="other">The other bus.</param>
    public void CopyFrom(AdbBus other)
    {
        ArgumentNullException.ThrowIfNull(other);
        HostPullsLow = other.HostPullsLow;
        Line = other.Line;
        for (int i = 0; i < _devices.Count; i++) { _devices[i].CopyFrom(other._devices[i]); }
        _next = other._next;
    }

    /// <summary>
    ///  Brings the line and the devices to a time. Called every few microseconds, which is as finely as they see it.
    /// </summary>
    /// <param name="now">The time, which never goes back.</param>
    public void Run(ulong now)
    {
        if (now < _next) { return; }
        bool line = !HostPullsLow;
        foreach (AdbDevice device in _devices) { line &= !device.PullsLow; }
        Line = line;
        ulong next = ulong.MaxValue;
        bool after = !HostPullsLow;
        foreach (AdbDevice device in _devices)
        {
            device.Run(now, line);
            next = Math.Min(next, device.Deadline);
            after &= !device.PullsLow;
        }

        // What a device has done to the line shows the next time.
        _next = after == line ? next : 0;
    }
}
