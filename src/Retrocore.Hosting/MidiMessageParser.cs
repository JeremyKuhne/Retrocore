// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Makes whole messages of the bytes on a MIDI cable, as the MIDI 1.0 specification has a receiver do.
/// </summary>
/// <param name="take">Takes each message, with its status.</param>
internal sealed class MidiMessageParser(Action<byte[]> take)
{
    // The longest exclusive message that is kept: longer than any that a synthesizer's bank needs.
    private const int LongestExclusive = 1 << 20;

    private readonly List<byte> _message = [];
    private byte _status;

    /// <summary>
    ///  Takes the next byte.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Add(byte value)
    {
        // A real-time byte can come inside any message, and leaves it as it is. Two of them have no meaning.
        if (value >= 0xF8)
        {
            if (value is not (0xF9 or 0xFD)) { take([value]); }
            return;
        }

        if (value >= 0x80)
        {
            // Any status ends an exclusive message.
            if (_status == 0xF0) { End(0xF7); }
            _message.Clear();
            _status = value;
            if (value is 0xF4 or 0xF5 or 0xF7)
            {
                // Two that have no meaning, and an end with no start.
                _status = 0;
                return;
            }

            _message.Add(value);
            if (Length == 1) { End(); }
            return;
        }

        if (_status == 0) { return; }
        if (_message.Count == 0) { _message.Add(_status); }
        if (_message.Count < LongestExclusive) { _message.Add(value); }
        if (_message.Count == Length) { End(); }
    }

    /// <summary>
    ///  Forgets what there is of a message, as when the cable is pulled.
    /// </summary>
    internal void Clear()
    {
        _message.Clear();
        _status = 0;
    }

    private int Length => _status switch
    {
        0xF0 => int.MaxValue,
        0xF1 or 0xF3 => 2,
        0xF2 => 3,
        > 0xF0 => 1,
        _ => (_status & 0xE0) == 0xC0 ? 2 : 3
    };

    private void End(byte? last = null)
    {
        if (last is { } value) { _message.Add(value); }
        take([.. _message]);
        _message.Clear();

        // Only a voice message's status serves the next one too.
        if (_status >= 0xF0) { _status = 0; }
    }
}
