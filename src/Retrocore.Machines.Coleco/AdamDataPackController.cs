// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Digital Data Pack controller on the Adam's memory and I/O board: a 6801 in mode 6 running its 2K of firmware
///  (<c>tape rev a 8865.u24</c>), with 1K of RAM, two drives and its node on ADAMnet.
/// </summary>
/// <remarks>
///  <para>
///   Follows MAME 0.289's <c>ddp.cpp</c> (BSD-3-Clause, copyright holder Curt Coder), whose license
///   THIRD-PARTY-NOTICES carries, for the 6801's wiring; <see cref="AdamDataPackDrive"/> says where the transport
///   follows the Technical Reference Manual instead.
///  </para>
/// </remarks>
public sealed class AdamDataPackController
{
    private readonly AdamDataPackDrive[] _drives = [new(1), new(2)];
    private readonly AdamDataPackPins _pins;

    /// <summary>
    ///  Creates the controller, reset: its 6801 reads its mode, 6, from port 2.
    /// </summary>
    /// <param name="rom">The firmware, 2K.</param>
    /// <param name="net">The network.</param>
    internal AdamDataPackController(ReadOnlySpan<byte> rom, AdamNet net)
    {
        _pins = new(_drives, net);
        AdamDataPackBus bus = new();
        Processor = new(bus, _pins, rom);
        bus.Connect(Processor);
        Processor.AllowSleep();
        Reset();
    }

    /// <summary>
    ///  Gets the 6801.
    /// </summary>
    public M6801Microcomputer<AdamDataPackBus, AdamDataPackPins> Processor { get; }

    /// <summary>
    ///  Gets the drives: the Adam's own, then a second.
    /// </summary>
    public IReadOnlyList<AdamDataPackDrive> Drives => _drives;

    /// <summary>
    ///  Resets the 6801, which reads mode 6 from port 2 as the network's reset holds it.
    /// </summary>
    public void Reset()
    {
        _pins.Resetting = true;
        Processor.Reset();
        _pins.Resetting = false;
    }

    /// <summary>
    ///  Runs one E cycle: the 6801's, then the tapes'.
    /// </summary>
    internal void StepCycle()
    {
        Processor.StepOrSleep();
        _drives[0].Step();
        _drives[1].Step();
    }
}
