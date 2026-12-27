// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What the ADAMnet master 6801's pins connect to: its DMA path into the Z80's RAM and the network.
/// </summary>
/// <remarks>
///  <para>
///   Ports 1 and 4 give the address (BA8-BA15 and BA0-BA7) and port 3 the data. Port 2 bit 0 is _DMA, which asks
///   the MIOC for the bus (the Z80's BUSRQ), bit 2 is _BWR (low to write the Z80's RAM, high to read it), bit 3 the
///   network's receive line and bit 4 its transmit line; bits 0 to 2 read the mode, 7. With _DMA low, port 3's output
///   strobe (OS3, SC2) moves one byte: a write stores port 3's output at the address, and a read puts the byte on
///   port 3's inputs and strobes IS3 to latch it. MAME's <c>adam.cpp</c> wires it so (see
///   <see cref="AdamMachine"/>).
///  </para>
/// </remarks>
public sealed class AdamMasterPins : IM6801Pins
{
    private readonly byte[] _ram;
    private readonly AdamNet _net;
    private byte _dataIn;

    /// <summary>
    ///  Creates the pins on the Z80's RAM and the network.
    /// </summary>
    /// <param name="ram">The Z80's RAM.</param>
    /// <param name="net">The network.</param>
    internal AdamMasterPins(byte[] ram, AdamNet net)
    {
        _ram = ram;
        _net = net;
    }

    /// <summary>
    ///  Gets the address on BA0-BA15.
    /// </summary>
    public ushort Address { get; private set; }

    /// <summary>
    ///  Gets whether _DMA is low: the master wants the Z80's bus.
    /// </summary>
    public bool DmaRequested { get; private set; }

    /// <summary>
    ///  Gets whether _BWR is low: a strobe writes the Z80's RAM.
    /// </summary>
    public bool Writing { get; private set; }

    /// <summary>
    ///  Gets the byte the last DMA read put on port 3: 0 before the first, as in MAME.
    /// </summary>
    public byte DataOut { get; private set; }

    /// <summary>
    ///  Gets whether a DMA read is waiting for IS3 to strobe its byte into the latch.
    /// </summary>
    internal bool InputStrobePending { get; set; }

    /// <inheritdoc/>
    public bool HasCaptureInput => false;

    /// <inheritdoc/>
    public bool TrySubscribeSerialInput(Action<bool> changed) => _net.SubscribeSerialInput(changed);

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        2 => (byte)(0x07 | (_net.Level ? 0x08 : 0)),
        3 => DataOut,
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        // A pin not driven as an output floats high.
        byte level = (byte)(value | ~driven);
        switch (port)
        {
            case 1:
                Address = (ushort)((level << 8) | (Address & 0xFF));
                break;
            case 2:
                DmaRequested = (level & 0x01) == 0;
                Writing = (level & 0x04) == 0;
                _net.Drive(1, (level & 0x10) != 0);
                break;
            case 3:
                _dataIn = level;
                break;
            case 4:
                Address = (ushort)((Address & 0xFF00) | level);
                break;
        }
    }

    /// <inheritdoc/>
    public void StrobeOutput()
    {
        if (!DmaRequested) { return; }
        if (Writing)
        {
            _ram[Address] = _dataIn;
            return;
        }

        DataOut = _ram[Address];
        InputStrobePending = true;
    }
}
