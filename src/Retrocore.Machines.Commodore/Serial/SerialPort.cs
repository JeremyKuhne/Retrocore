// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  One device's connection to the <see cref="SerialBus"/>: the lines it pulls low, and on a drive, its ATN
///  acknowledge.
/// </summary>
public sealed class SerialPort
{
    private SerialBus? _bus;
    private SerialLines _low;
    private bool _atnAcknowledge;

    /// <summary>
    ///  Creates a port on no bus.
    /// </summary>
    public SerialPort() { }

    /// <summary>
    ///  Creates a port on a bus, which it tells when its lines change.
    /// </summary>
    /// <param name="bus">The bus.</param>
    /// <param name="answersAtn">Whether the device has an ATN acknowledge gate.</param>
    internal SerialPort(SerialBus bus, bool answersAtn)
    {
        _bus = bus;
        AnswersAtn = answersAtn;
    }

    /// <summary>
    ///  Gets whether the device answers ATN in hardware, as a 1541's XOR gate does: it pulls DATA while ATN is held and
    ///  <see cref="AtnAcknowledge"/> is not set, or while ATN is let go and it is. The bus works the gate out from ATN
    ///  as either changes, so every device sees the answer as ATN changes, not when the drive next runs.
    /// </summary>
    public bool AnswersAtn { get; }

    /// <summary>
    ///  Gets or sets ATNA, the level the device's ATN acknowledge gate compares with ATN held; a device without the
    ///  gate ignores it.
    /// </summary>
    public bool AtnAcknowledge
    {
        get => _atnAcknowledge;
        set
        {
            if (value != _atnAcknowledge)
            {
                _atnAcknowledge = value;
                if (AnswersAtn) { _bus?.Update(); }
            }
        }
    }

    /// <summary>
    ///  Gets or sets the lines the device's pins pull low; an ATN acknowledge gate's pull is the bus's to work out.
    /// </summary>
    public SerialLines Low
    {
        get => _low;
        set
        {
            if (value != _low)
            {
                _low = value;
                _bus?.Update();
            }
        }
    }

    /// <summary>
    ///  Takes the port off its bus, which no longer hears from it.
    /// </summary>
    internal void Disconnect() => _bus = null;

    /// <summary>
    ///  Pulls a line low or releases it.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="low">Whether the device pulls it low.</param>
    public void Pull(SerialLines line, bool low) => Low = low ? Low | line : Low & ~line;

    /// <summary>
    ///  Sets the lines the device's pins pull low and its ATNA together, as one change to the bus.
    /// </summary>
    /// <param name="low">The lines its pins pull low.</param>
    /// <param name="atnAcknowledge">ATNA.</param>
    internal void Drive(SerialLines low, bool atnAcknowledge)
    {
        if (low == _low && atnAcknowledge == _atnAcknowledge)
        {
            return;
        }

        _low = low;
        _atnAcknowledge = atnAcknowledge;
        _bus?.Update();
    }
}
