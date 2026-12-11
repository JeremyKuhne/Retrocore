// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Keyboard
{
    /// <summary>
    ///  Captures the keyboard's state: the keys down, the key being typed, the keys still to type and a GRPH, CODE or
    ///  NUM typed for the next.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() => new([.. _columns], [.. _typed], _current, _remaining, _keyDown, _prefix);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        snapshot.Columns.CopyTo(_columns, 0);
        _typed.Clear();
        foreach ((Trs80Model100Key Key, Trs80Model100Modifiers Modifiers) key in snapshot.Typed)
        {
            _typed.Enqueue(key);
        }

        _current = snapshot.Current;
        _remaining = snapshot.Remaining;
        _keyDown = snapshot.KeyDown;
        _prefix = snapshot.Prefix;
    }
}
