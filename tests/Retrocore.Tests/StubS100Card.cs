// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;

namespace Retrocore.Tests;

/// <summary>
///  Test <see cref="IS100Card"/> stub answering a single 256-byte S-100 memory page with an optional <c>READY</c> hold
///  duration.
/// </summary>
internal sealed class StubS100Card : IS100Card
{
    private readonly byte _page;
    private readonly MemoryKind _kind;
    private readonly byte _value;
    private readonly int _holdCycles;
    private int _remaining;
    private bool _wasReading;

    /// <summary>
    ///  Creates a stub S-100 card answering <paramref name="page"/>.
    /// </summary>
    /// <param name="page">The 256-byte page number (<c>$00</c>–<c>$FF</c>) answered by the card.</param>
    /// <param name="kind">The <see cref="MemoryKind"/> reported for <paramref name="page"/>.</param>
    /// <param name="value">The byte returned by reads and peeks.</param>
    /// <param name="holdCycles">The number of CPU cycles to assert <see cref="Holds"/> when a read begins.</param>
    public StubS100Card(byte page, MemoryKind kind, byte value, int holdCycles = 0)
    {
        _page = page;
        _kind = kind;
        _value = value;
        _holdCycles = holdCycles;
    }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => [];

    /// <inheritdoc/>
    public bool Holds => _remaining > 0;

    /// <inheritdoc/>
    public MemoryKind Answers(ushort address) => (address >> 8) == _page ? _kind : MemoryKind.None;

    /// <inheritdoc/>
    public byte Read(ushort address) => _value;

    /// <inheritdoc/>
    public byte Peek(ushort address) => _value;

    /// <inheritdoc/>
    public void Tick(ushort address, bool reading)
    {
        if (_remaining > 0)
        {
            _remaining--;
        }
        else if (reading && !_wasReading && (address >> 8) == _page && _holdCycles > 0)
        {
            _remaining = _holdCycles;
        }

        _wasReading = reading;
    }
}
