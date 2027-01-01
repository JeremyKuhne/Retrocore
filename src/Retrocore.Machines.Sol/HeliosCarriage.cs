// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The shared voice-coil head positioner carriage of one PerSci 270 dual diskette drive, carrying the read/write/erase
///  heads of an even and odd unit pair together across tracks <c>0</c>–<c>76</c> (<em>Helios II Disk Memory System
///  Manual</em>, 730009, 2nd printing, Mar 1978, §1.4 p. 1-2, §2.3.5 D p. 2-5, §7.12.1 B &amp; §7.12.2 D pp. 7-59..60).
/// </summary>
internal sealed class HeliosCarriage
{
    // Track-to-track seek including settling is < 10 ms (§2.3.5 D.1, p. 2-5); 4 ms (~8,182 states) models fast
    // voice-coil settling after a single step or high-speed multi-track step train (§7.12.2 D, p. 7-60).
    private const ulong StepSettleStates = SolTiming.ClockHertz * 4 / 1000;

    // Restore-to-track-0 time: 2 ms minimum + 0.5 ms per track crossed, well within the 100 ms full-stroke limit.
    private const ulong MinimumRestoreStates = SolTiming.ClockHertz * 2 / 1000;
    private const ulong PerTrackRestoreStates = SolTiming.ClockHertz / 2000;

    private ulong _seekCompleteAt;

    /// <summary>
    ///  Gets the current physical track (<c>0</c> to <see cref="HeliosDisk.Tracks"/> - 1).
    /// </summary>
    internal int Track { get; private set; }

    /// <summary>
    ///  Reports whether the positioner has settled within track center (<c>-SEEK COMPLETE</c> active-low).
    /// </summary>
    /// <param name="clock">The controller's elapsed CPU clock states.</param>
    /// <returns><see langword="true"/> when seek or restore has completed.</returns>
    internal bool IsSeekComplete(ulong clock) => clock >= _seekCompleteAt;

    /// <summary>
    ///  Steps the carriage one track inward (toward track 76) or outward (toward track 0).
    /// </summary>
    /// <param name="inward">
    ///  <see langword="true"/> to step toward higher tracks; <see langword="false"/> toward 0.
    /// </param>
    /// <param name="clock">The controller's elapsed CPU clock states.</param>
    internal void Step(bool inward, ulong clock)
    {
        Track = Math.Clamp(Track + (inward ? 1 : -1), 0, HeliosDisk.Tracks - 1);
        _seekCompleteAt = clock + StepSettleStates;
    }

    /// <summary>
    ///  Repositions the carriage directly to Track 00 (<c>-RESTORE</c> active-low, §7.12.3 pin 12, p. 7-65).
    /// </summary>
    /// <param name="clock">The controller's elapsed CPU clock states.</param>
    internal void Restore(ulong clock)
    {
        int distance = Track;
        Track = 0;
        ulong settle = MinimumRestoreStates + ((ulong)distance * PerTrackRestoreStates);
        _seekCompleteAt = Math.Max(_seekCompleteAt, clock + settle);
    }
}
