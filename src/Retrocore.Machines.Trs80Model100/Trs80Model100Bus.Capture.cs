// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Bus
{
    /// <summary>
    ///  Captures the bus's state: RAM, its ports, and the deck, 8155, clock, panel and keyboard.
    /// </summary>
    /// <returns>The snapshot.</returns>
    /// <remarks>
    ///  <para>
    ///   The ROMs are fixed and the speaker's sound is the host's output, so neither is captured.
    ///  </para>
    /// </remarks>
    internal Snapshot CaptureState() => new(
        new State
        {
            Select = _select,
            Control = _control,
            Speaker = Speaker,
            ModemControl = ModemControl,
            UartFormat = UartFormat
        },
        [.. _ram],
        Cassette.CaptureState(),
        Pio.CaptureState(),
        Clock.CaptureState(),
        Lcd.CaptureState(),
        Keyboard.CaptureState());

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        _select = snapshot.State.Select;
        _control = snapshot.State.Control;
        Speaker = snapshot.State.Speaker;
        ModemControl = snapshot.State.ModemControl;
        UartFormat = snapshot.State.UartFormat;
        snapshot.Ram.CopyTo(_ram, 0);
        Cassette.RestoreState(snapshot.Cassette);
        Pio.RestoreState(snapshot.Pio);
        Clock.RestoreState(snapshot.Clock);
        Lcd.RestoreState(snapshot.Lcd);
        Keyboard.RestoreState(snapshot.Keyboard);
    }
}
