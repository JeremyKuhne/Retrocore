// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What the printer 6801's pins connect to: the mechanism and the network.
/// </summary>
/// <remarks>
///  <para>
///   As MAME's <c>printer.cpp</c> wires them, with which motor is which worked out from the firmware: port 1 drives
///   the carriage's stepper (bits 0 to 3, MAME's M2) and the wheel's (bits 4 to 7, M3); port 2 bits 0 to 2 read the
///   mode, 7, bit 3 is the network's receive line and bit 4 its transmit line; port 3 reads high; port 4 drives the hammer (bit 0), the ribbon (bit 1) and the platen motor (bit 2 drive,
///   bit 3 brake), and reads the left margin (bit 4), the platen's detent (bit 5) and the wheel's home (bit 6)
///   switches and the self-test switch (bit 7, low to test).
///  </para>
/// </remarks>
public sealed class AdamPrinterPins : IM6801Pins
{
    private readonly AdamNet _net;
    private byte _phases = 0xFF;

    /// <summary>
    ///  Creates the pins on the mechanism and the network.
    /// </summary>
    /// <param name="mechanism">The mechanism.</param>
    /// <param name="net">The network.</param>
    internal AdamPrinterPins(AdamPrinterMechanism mechanism, AdamNet net)
    {
        Mechanism = mechanism;
        _net = net;
    }

    /// <summary>
    ///  Gets the mechanism.
    /// </summary>
    internal AdamPrinterMechanism Mechanism { get; }

    /// <summary>
    ///  Gets or sets whether the self-test switch is pressed, so the firmware, which reads it as it starts, types its
    ///  test line over and over.
    /// </summary>
    internal bool SelfTest { get; set; }

    /// <inheritdoc/>
    public bool HasCaptureInput => false;

    /// <inheritdoc/>
    public bool TrySubscribeSerialInput(Action<bool> changed) => _net.SubscribeSerialInput(changed);

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        2 => (byte)(0x07 | (_net.Level ? 0x08 : 0)),
        4 => (byte)(Mechanism.Switches | (SelfTest ? 0 : 0x80)),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        byte level = (byte)(value | ~driven);
        switch (port)
        {
            case 1:
                Mechanism.SetPhases(_phases, level);
                _phases = level;
                break;
            case 2:
                _net.Drive(8, (level & 0x10) != 0);
                break;
            case 4:
                Mechanism.SetSolenoids(level);
                break;
        }
    }

    /// <inheritdoc/>
    public void StrobeOutput()
    {
    }
}
