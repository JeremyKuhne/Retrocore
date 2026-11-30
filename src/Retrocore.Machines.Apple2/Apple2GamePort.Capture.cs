// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2GamePort
{
    /// <summary>
    ///  Captures the game port's state: the paddles and buttons as the host last set them, and when the paddle timers
    ///  were started.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() => new([.. _paddles], [.. _buttons], _triggered);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        snapshot.Paddles.CopyTo(_paddles, 0);
        snapshot.Buttons.CopyTo(_buttons, 0);
        _triggered = snapshot.Triggered;
    }
}
