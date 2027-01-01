// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Keyboard
{
    /// <summary>
    ///  Captures the keyboard's state: the keys down, the typed key held or released, and the keys still to type.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() => new(
        new State
        {
            Rows = BinaryPrimitives.ReadUInt64LittleEndian(_rows),
            Remaining = _remaining,
            Typing = _current is not null,
            TypingKey = _current?.Key ?? default,
            TypingShift = _current?.Shift ?? false,
            TypingLead = _current?.Lead,
            Leading = _leading,
            ReadRows = _readRows,
            Waited = _waited
        },
        _typed.ToArray());

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        State state = snapshot.State;
        BinaryPrimitives.WriteUInt64LittleEndian(_rows, state.Rows);
        _remaining = state.Remaining;
        _current = state.Typing ? (state.TypingKey, state.TypingShift, state.TypingLead) : null;
        _leading = state.Leading;
        _readRows = state.ReadRows;
        _waited = state.Waited;
        _typed.Clear();
        foreach ((Trs80Key Key, bool Shift, Trs80Key? Lead) key in snapshot.Typed)
        {
            _typed.Enqueue(key);
        }
    }
}
