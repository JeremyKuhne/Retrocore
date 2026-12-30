// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What the disk drive's 6801's ports connect to: the WD2793's drive lines, the drive and the network.
/// </summary>
/// <remarks>
///  <para>
///   As MAME 0.289's <c>fdc.cpp</c> wires them: port 1's inputs are bit 0 the disk in place (low with a disk in), bit 2
///   the WD2793's DRQ and bit 7 switch SW3 (low for the first disk drive, DS1; high for the second, DS2); its outputs
///   are bit 3 _DDEN (low for double density), bit 5 the drive's select and bit 6 its motor (high runs it); bit 4, the
///   320K drive's side select, is not wired. Port 2 reads the mode, 2, on bits 0 to 2 and the network's receive line
///   on bit 3; bit 4 is its transmit line.
///  </para>
/// </remarks>
public sealed class AdamDiskPins : IM6801Pins
{
    private readonly WesternDigitalFloppyDiskController _chip;
    private readonly AdamNet _net;
    private readonly int _node;
    private readonly bool _second;

    /// <summary>
    ///  Creates the pins.
    /// </summary>
    /// <param name="chip">The WD2793, with the drive as its drive 0.</param>
    /// <param name="net">The network.</param>
    /// <param name="node">The node's bit on the network.</param>
    /// <param name="second">Whether SW3 sets it as the second disk drive.</param>
    internal AdamDiskPins(WesternDigitalFloppyDiskController chip, AdamNet net, int node, bool second)
    {
        _chip = chip;
        _net = net;
        _node = node;
        _second = second;
    }

    /// <inheritdoc/>
    public bool HasCaptureInput => false;

    /// <summary>
    ///  Gets whether the firmware has the drive selected.
    /// </summary>
    internal bool IsSelected { get; private set; }

    /// <inheritdoc/>
    public bool TrySubscribeSerialInput(Action<bool> changed) => _net.SubscribeSerialInput(changed);

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        1 => (byte)((_chip.Disk(0) is null ? 0x01 : 0) | (_chip.DataRequest ? 0x04 : 0) | (_second ? 0x80 : 0)),
        2 => (byte)(2 | (_net.Level ? 0x08 : 0)),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        byte level = (byte)(value | ~driven);
        switch (port)
        {
            case 1:
                IsSelected = (level & 0x20) != 0;
                _chip.Control(
                    drive: IsSelected ? 0 : -1,
                    side: 0,
                    motor: (level & 0x40) != 0,
                    doubleDensity: (level & 0x08) == 0);

                break;
            case 2:
                _net.Drive(_node, (level & 0x10) != 0);
                break;
        }
    }

    /// <inheritdoc/>
    public void StrobeOutput()
    {
    }
}
