// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  The Small Computer System Interface's bus: eight data lines, their parity and nine control signals, each true where
///  any device makes it true.
/// </summary>
/// <remarks>
///  <para>
///   The bus has no clock: a device answers a change of its signals with changes of its own (ANSI X3.131-1986, section
///   5). Here the devices answer at once, in the order they were added, until none changes anything, so the standard's
///   delays take no time. Every device sees the same signals before
///   any sees the answers to them.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class ScsiBus
{
    [NotState("Set as the machine is built")]
    private readonly List<IScsiDevice> _devices = [];
    private bool _isSettling;
    private bool _isStale;

    /// <summary>
    ///  Gets the control signals that are true.
    /// </summary>
    public ScsiSignals Signals { get; private set; }

    /// <summary>
    ///  Gets the byte on the data lines, 0 where nothing drives them.
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether a device drives the data lines, and so gives them their odd parity.
    /// </summary>
    public bool IsDataDriven { get; private set; }

    /// <summary>
    ///  Gets the devices.
    /// </summary>
    public IReadOnlyList<IScsiDevice> Devices => _devices;

    /// <summary>
    ///  Connects a device.
    /// </summary>
    /// <param name="device">The device.</param>
    public void Add(IScsiDevice device)
    {
        ArgumentNullException.ThrowIfNull(device);
        _devices.Add(device);
        Update();
    }

    /// <summary>
    ///  Disconnects a device, if it is connected.
    /// </summary>
    /// <param name="device">The device.</param>
    public void Remove(IScsiDevice device)
    {
        if (_devices.Remove(device)) { Update(); }
    }

    /// <summary>
    ///  Takes what the devices drive now, and has them answer each other until the bus settles.
    /// </summary>
    public void Update()
    {
        _isStale = true;
        if (_isSettling) { return; }
        _isSettling = true;
        try
        {
            while (_isStale)
            {
                _isStale = false;
                if (!Combine()) { continue; }
                foreach (IScsiDevice device in _devices) { device.BusChanged(this); }
                _isStale = true;
            }
        }
        finally
        {
            _isSettling = false;
        }
    }

    // Takes the lines from what the devices drive, and says whether any changed.
    private bool Combine()
    {
        ScsiSignals signals = ScsiSignals.None;
        byte data = 0;
        bool isDriven = false;
        foreach (IScsiDevice device in _devices)
        {
            signals |= device.Signals;
            if (device.Data is not { } driven) { continue; }
            data |= driven;
            isDriven = true;
        }

        if (signals == Signals && data == Data && isDriven == IsDataDriven) { return false; }
        (Signals, Data, IsDataDriven) = (signals, data, isDriven);
        return true;
    }
}
