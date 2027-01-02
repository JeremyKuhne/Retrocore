// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

/// <summary>
///  The Commodore 64's skip of LOAD's transfer from a 1541.
/// </summary>
/// <param name="target">The target.</param>
internal sealed class C64DiskSkip(C64DebugTarget target) : SerialDiskSkip<C64Bus>(
    target,
    target.Machine.Processor,
    new(Load: 0xF49E, Loop: 0xF4F3, Ready: 0xEE20, StopPressed: 0x7F, s_kernals))
{
    // 901227-01, -02 and -03.
    private static readonly string[] s_kernals =
    [
        "F585600A2E47D0224459E878184D3F4CCE2665BFCCE65E61732530C6D89C4269",
        "675CF19A3E04BF68E41CC7A9010B353E51845ED9069DB65496C52B79F1E1385F",
        "83C60D47047D7BEAB8E5B7BF6F67F80DAA088B7A6A27DE0D7E016F6484042721"
    ];

    private readonly C64Machine _machine = target.Machine;

    /// <inheritdoc/>
    protected override IEnumerable<Cbm1541> Drives => _machine.Disks.OfType<Cbm1541>();

    /// <inheritdoc/>
    protected override bool IsKernalMapped => _machine.Bus.Area(0xF4F3) == C64MemoryArea.Kernal;

    /// <inheritdoc/>
    protected override byte PeekKernal(ushort address) => _machine.Bus.PeekRom(C64Bank.Kernal, address) ?? 0;

    /// <inheritdoc/>
    protected override byte Peek(ushort address) => _machine.Bus.Peek(address);

    /// <inheritdoc/>
    protected override void Write(ushort address, byte value) => _machine.Bus.Write(address, value);

    /// <inheritdoc/>
    protected override bool IsMemory(ushort address) => _machine.Bus.WriteArea(address) == C64MemoryArea.Ram;
}
