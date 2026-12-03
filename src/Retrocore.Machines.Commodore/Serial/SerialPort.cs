// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  One device's connection to the <see cref="SerialBus"/>: the lines it pulls low.
/// </summary>
public sealed class SerialPort
{
    private SerialBus? _bus;
    private SerialLines _low;

    /// <summary>
    ///  Creates a port on no bus.
    /// </summary>
    public SerialPort() { }

    /// <summary>
    ///  Creates a port on a bus, which it tells when its lines change.
    /// </summary>
    /// <param name="bus">The bus.</param>
    internal SerialPort(SerialBus bus) => _bus = bus;

    /// <summary>
    ///  Gets or sets the lines the device pulls low.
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
}
