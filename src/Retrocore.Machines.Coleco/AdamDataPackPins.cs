// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What the Digital Data Pack drive's 6801's pins connect to: its two drives and the network.
/// </summary>
/// <remarks>
///  <para>
///   As MAME's <c>ddp.cpp</c> wires them: port 1 bit 0 is SPEED SELECT, bits 1 and 2 the drives' STOP, bit 3 _GO FWD,
///   bit 4 _GO REV, bit 5 BRAKE and bits 6 and 7 the drives' _WRENABLE. Port 2 bit 0 is WRT DATA, bit 1 reads the
///   second drive's cassette in place, bit 2 is TRACK A/B (high for A), bit 3 the network's receive line and bit 4
///   its transmit line; bits 0 to 2 read the mode, 6, in reset. Ports 3 and 4 carry the external bus, and port 4's
///   inputs are bits 3 and 4 the drives' MSENSE, bit 5 the first drive's cassette in place, bit 6 always high and bit 7
///   the drives' read data, ORed.
///  </para>
/// </remarks>
public sealed class AdamDataPackPins : IM6801Pins
{
    private readonly AdamNet _net;
    private readonly AdamDataPackDrive[] _drives;

    /// <summary>
    ///  Creates the pins on two drives and the network.
    /// </summary>
    /// <param name="drives">The drives.</param>
    /// <param name="net">The network.</param>
    internal AdamDataPackPins(AdamDataPackDrive[] drives, AdamNet net)
    {
        _drives = drives;
        _net = net;
    }

    /// <summary>
    ///  Gets or sets whether the network's reset holds the 6801, so port 2 reads the mode.
    /// </summary>
    internal bool Resetting { get; set; }

    /// <inheritdoc/>
    public bool HasCaptureInput => false;

    /// <inheritdoc/>
    public bool TrySubscribeSerialInput(Action<bool> changed) => _net.SubscribeSerialInput(changed);

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        2 => Resetting ? (byte)6 : (byte)((_drives[1].Pack is not null ? 0x02 : 0) | (_net.Level ? 0x08 : 0)),
        4 => ReadPort4(),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        byte level = (byte)(value | ~driven);
        switch (port)
        {
            case 1:
                for (int drive = 0; drive < 2; drive++)
                {
                    _drives[drive].SetTransport(
                        stop: (level & (0x02 << drive)) != 0,
                        brake: (level & 0x20) != 0,
                        goForward: (level & 0x08) == 0,
                        goReverse: (level & 0x10) == 0,
                        fast: (level & 0x01) != 0,
                        writeEnable: (level & (0x40 << drive)) == 0);
                }

                break;
            case 2:
                foreach (AdamDataPackDrive drive in _drives)
                {
                    drive.SetHead(track: (level & 0x04) != 0 ? 0 : 1, writeData: (level & 0x01) != 0);
                }

                _net.Drive(4, (level & 0x10) != 0);
                break;
        }
    }

    // Port 4's inputs: bit 6 high, the motion senses, the first cassette in place and the drives' read data, ORed.
    private byte ReadPort4()
    {
        int value = 0x40;
        if (_drives[0].IsMoving) { value |= 0x08; }
        if (_drives[1].IsMoving) { value |= 0x10; }
        if (_drives[0].Pack is not null) { value |= 0x20; }
        if (_drives[0].ReadNegative || _drives[1].ReadNegative) { value |= 0x80; }
        return (byte)value;
    }

    /// <inheritdoc/>
    public void StrobeOutput()
    {
    }
}
