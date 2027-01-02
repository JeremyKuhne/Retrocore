// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Hosting;

/// <summary>
///  The VIC-20's skip of LOAD's transfer from a 1540 or 1541.
/// </summary>
/// <param name="target">The target.</param>
internal sealed class Vic20DiskSkip(Vic20DebugTarget target) : SerialDiskSkip<Vic20Bus>(
    target,
    target.Machine.Processor,
    new(Load: 0xF542, Loop: 0xF58A, Ready: 0xEF26, StopPressed: 0xFE, s_kernals))
{
    // 901486-06 and -07.
    private static readonly string[] s_kernals =
    [
        "8FC94BD895F488AC0AE1A52ABDC32988CD63C777770B89A9D415513098535CC2",
        "FF6D1416B91A71F5240A5BB8ADC9FDC1B955374C48322CA47B3E436334F168FB"
    ];

    private readonly Vic20Machine _machine = target.Machine;

    /// <inheritdoc/>
    protected override IEnumerable<Cbm1541> Drives => _machine.Disks;

    /// <inheritdoc/>
    protected override bool IsKernalMapped => true;

    /// <inheritdoc/>
    protected override byte PeekKernal(ushort address) => _machine.Bus.Peek(address);

    /// <inheritdoc/>
    protected override byte Peek(ushort address) => _machine.Bus.Peek(address);

    /// <inheritdoc/>
    protected override void Write(ushort address, byte value) => _machine.Bus.Write(address, value);

    /// <inheritdoc/>
    protected override bool IsMemory(ushort address) =>
        _machine.Bus.Area(address) is Vic20MemoryArea.Ram or Vic20MemoryArea.ExpansionRam;
}
