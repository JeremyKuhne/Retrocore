// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The far end of a serial line sending characters to a port: queued characters go out paced by the line's
///  character time, as <see cref="Advance"/> says, one at most each call, and each only when the port's receiver can
///  take it.
/// </summary>
/// <remarks>
///  <para>
///   Waiting for <see cref="ISerialLine.CanReceive"/> is what a line with flow control does, so typing ahead, pasting
///   or sending a file never overruns the receiver: an ACIA's next character waits until the program has read the
///   last, and a port that clocks its own bits waits until its line is idle. A port that cannot take characters at
///   all, such as one whose cable carries no data, holds them until it can or until <see cref="Clear"/>.
///  </para>
///  <para>
///   Time is counted in the caller's units; <c>unitsPerCycle</c> of them make one of the cycles that
///   <see cref="ISerialLine.CyclesPerCharacter"/> counts.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class SerialSender : ISerialInput
{
    private readonly Queue<byte> _queue = new();
    [NotState("Set as the machine is built")]
    private readonly ISerialLine _line;
    private readonly int _unitsPerCycle;
    private long _wait;

    /// <summary>
    ///  Gets or sets the callback when characters are queued.
    /// </summary>
    [NotState("Set as the machine is built")]
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Creates a sender to a port.
    /// </summary>
    /// <param name="line">The port.</param>
    /// <param name="unitsPerCycle">The time units in one of the port's cycles.</param>
    public SerialSender(ISerialLine line, int unitsPerCycle = 1)
    {
        ArgumentNullException.ThrowIfNull(line);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(unitsPerCycle);
        _line = line;
        _unitsPerCycle = unitsPerCycle;
    }

    /// <inheritdoc/>
    public int Pending => _queue.Count;

    /// <summary>
    ///  Gets whether no characters are queued and the last character's time has ended.
    /// </summary>
    public bool IsIdle => _queue.Count == 0 && _wait == 0;

    /// <summary>
    ///  Queues a character to send after those already queued.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Send(byte value)
    {
        _queue.Enqueue(value);
        Wake?.Invoke();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A sender always takes characters; they wait for a receiver that cannot take them yet.
    ///  </para>
    /// </remarks>
    public string? Refusal => null;

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<byte> values)
    {
        _queue.EnsureCapacity(_queue.Count + values.Length);
        foreach (byte value in values) { _queue.Enqueue(value); }
        Wake?.Invoke();
    }

    /// <summary>
    ///  Forgets the characters not yet sent; the one on the line finishes its time.
    /// </summary>
    public void Clear() => _queue.Clear();

    /// <summary>
    ///  Advances time: sends the next character when the last one's time is up and the receiver can take it, then
    ///  counts the units passed against the character on the line; with none on the line, they count for nothing.
    /// </summary>
    /// <param name="units">The time units passed.</param>
    /// <remarks>
    ///  <para>
    ///   A character's time on the line starts as the time of the one before it ends, unless a call ended after that
    ///   with nothing to send or the receiver not ready; then it starts when the character is sent. The next
    ///   character goes at the first call that starts once that time is up and the receiver can take it.
    ///  </para>
    /// </remarks>
    public void Advance(int units)
    {
        if (_wait <= 0 && _queue.Count != 0 && _line.CanReceive)
        {
            _line.Receive(_queue.Dequeue());
            _wait += (long)_line.CyclesPerCharacter * _unitsPerCycle;
        }

        _wait -= units;
        if (_wait < 0 && (_queue.Count == 0 || !_line.CanReceive)) { _wait = 0; }
    }
}
