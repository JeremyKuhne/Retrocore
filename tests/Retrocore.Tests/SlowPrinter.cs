// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Tests;

/// <summary>
///  A printer that is busy for a time after each character, and acknowledges it as that ends. It notes whether the
///  computer ever sent one while it was busy.
/// </summary>
/// <param name="ticksPerCharacter">How long it is busy, in its port's ticks.</param>
internal sealed class SlowPrinter(long ticksPerCharacter) : IParallelPrinter
{
    private readonly List<byte> _characters = [];
    private PrinterLines _lines = PrinterLines.Selected;
    private long _busy;

    /// <summary>
    ///  Gets the characters that it took.
    /// </summary>
    public IReadOnlyList<byte> Characters => _characters;

    /// <summary>
    ///  Gets how many characters came while it was busy.
    /// </summary>
    public int Lost { get; private set; }

    /// <inheritdoc/>
    public OutputDevice Device { get; } = OutputDevice.Printer("A slow printer", "the test's port");

    /// <inheritdoc/>
    public PrinterLines Lines
    {
        get => _lines;
        set
        {
            if (_lines != value)
            {
                _lines = value;
                LinesChanged?.Invoke();
            }
        }
    }

    /// <inheritdoc/>
    public Action? LinesChanged { get; set; }

    /// <inheritdoc/>
    public void Strobe(byte value)
    {
        if ((_lines & PrinterLines.Busy) != 0)
        {
            Lost++;
            return;
        }

        _characters.Add(value);
        _busy = ticksPerCharacter;
        Lines |= PrinterLines.Busy;
    }

    /// <inheritdoc/>
    public void Advance(long ticks)
    {
        Lines &= ~PrinterLines.Acknowledge;
        if ((_lines & PrinterLines.Busy) != 0 && (_busy -= ticks) <= 0)
        {
            Lines = (_lines & ~PrinterLines.Busy) | PrinterLines.Acknowledge;
        }
    }

    ulong IStateful.StateLayout => 0;

    void IStateful.WriteState(StateWriter writer) => throw new NotSupportedException();

    void IStateful.ReadState(StateReader reader) => throw new NotSupportedException();
}
