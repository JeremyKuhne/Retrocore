// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The drives on an <see cref="Iwm"/>, as its pins reach them. Times are in clocks of its FCLK input.
/// </summary>
public interface IIwmDrives
{
    /// <summary>
    ///  Gets the SENSE input: the enabled drive's write protection, or the status a 3.5-inch drive was asked for.
    /// </summary>
    bool Sense { get; }

    /// <summary>
    ///  Sets the phase and enable outputs, when either changes.
    /// </summary>
    /// <param name="phases">The phases, phase 0 in bit 0.</param>
    /// <param name="drive">The enabled drive, 1 or 2, or 0 for none.</param>
    void SetLines(int phases, int drive);

    /// <summary>
    ///  Turns the enabled drive's disk under the head, up to the next flux transition.
    /// </summary>
    /// <param name="clocks">The most clocks to turn for, at least one.</param>
    /// <param name="pulse">Whether it stopped at a transition, a pulse on RDDATA.</param>
    /// <returns>The clocks it turned for, at least one.</returns>
    int Read(int clocks, out bool pulse);

    /// <summary>
    ///  Turns the enabled drive's disk with the write request on.
    /// </summary>
    /// <param name="clocks">The clocks to turn for.</param>
    /// <param name="transition">Whether WRDATA changes at their end.</param>
    void Write(int clocks, bool transition);

    /// <summary>
    ///  Lets time pass while the IWM enables no drive.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    void Wait(ulong clocks);
}
