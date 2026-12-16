// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Bus
{
    /// <summary>
    ///  Captures the bus's state: RAM, its ports, and the deck, 8155, UART, clock, panel, keyboard and disk drive.
    /// </summary>
    /// <returns>The snapshot.</returns>
    /// <remarks>
    ///  <para>
    ///   The ROMs are fixed, and the speaker's sound, the printer's and serial port's output and the characters the
    ///   host has queued to send are the host's, so none is captured; nor is the disk drive's disk or folder. What the
    ///   drive has sent and the line not yet delivered is.
    ///  </para>
    /// </remarks>
    internal Snapshot CaptureState() => new(
        new State
        {
            Select = _select,
            Control = _control,
            Speaker = Speaker,
            ModemControl = ModemControl,
            SerialReady = Serial.Ready,
            SerialStopped = Serial.Stopped,
            SerialFromDrive = Serial.FromDriveQueue,
            SerialDriveWait = Serial.DriveWait
        },
        [.. _ram],
        Cassette.CaptureState(),
        Pio.CaptureState(),
        Serial.Uart.CaptureState(),
        Clock.CaptureState(),
        Lcd.CaptureState(),
        Keyboard.CaptureState(),
        Serial.DiskDrive.Drive.CaptureState());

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
        Serial.Ready = snapshot.State.SerialReady;
        Serial.Stopped = snapshot.State.SerialStopped;
        Serial.FromDriveQueue = snapshot.State.SerialFromDrive ?? [];
        Serial.DriveWait = snapshot.State.SerialDriveWait;
        snapshot.Ram.CopyTo(_ram, 0);
        Cassette.RestoreState(snapshot.Cassette);
        Pio.RestoreState(snapshot.Pio);
        Serial.Uart.RestoreState(snapshot.Uart);
        Clock.RestoreState(snapshot.Clock);
        Lcd.RestoreState(snapshot.Lcd);
        Keyboard.RestoreState(snapshot.Keyboard);
        Serial.DiskDrive.Drive.RestoreState(snapshot.Tpdd);
    }
}
