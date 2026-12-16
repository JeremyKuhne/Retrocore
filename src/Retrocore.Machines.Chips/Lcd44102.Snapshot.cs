// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Lcd44102
{
    /// <summary>
    ///  An LCD driver's captured state, from <see cref="CaptureState"/>: its display RAM, its page and column, the
    ///  byte it last read out, and its display settings.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  A copy of the display RAM.
        /// </summary>
        internal readonly byte[] Ram;

        /// <summary>
        ///  The page reads and writes reach.
        /// </summary>
        internal readonly int Page;

        /// <summary>
        ///  The column reads and writes reach.
        /// </summary>
        internal readonly int Column;

        /// <summary>
        ///  The byte the last read latched.
        /// </summary>
        internal readonly byte Output;

        /// <summary>
        ///  Whether the display is on.
        /// </summary>
        internal readonly bool DisplayOn;

        /// <summary>
        ///  Whether the column counts up.
        /// </summary>
        internal readonly bool CountUp;

        /// <summary>
        ///  The page shown at the top of the display.
        /// </summary>
        internal readonly int StartPage;

        /// <summary>
        ///  Captures a driver's state.
        /// </summary>
        /// <param name="chip">The driver.</param>
        internal Snapshot(Lcd44102 chip)
        {
            Ram = [.. chip._ram];
            Page = chip._page;
            Column = chip._column;
            Output = chip._output;
            DisplayOn = chip.DisplayOn;
            CountUp = chip.CountUp;
            StartPage = chip.StartPage;
        }
    }
}
