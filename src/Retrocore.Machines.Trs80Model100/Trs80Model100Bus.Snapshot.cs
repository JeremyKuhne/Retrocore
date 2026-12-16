// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Tpdd;

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Bus
{
    /// <summary>
    ///  The bus's captured state, from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="State">The scalars.</param>
    /// <param name="Ram">A copy of RAM.</param>
    /// <param name="Cassette">The deck's state.</param>
    /// <param name="Pio">The 8155's state.</param>
    /// <param name="Uart">The UART's state.</param>
    /// <param name="Clock">The clock's state.</param>
    /// <param name="Lcd">The panel's state.</param>
    /// <param name="Keyboard">The keyboard's state.</param>
    /// <param name="Tpdd">The Portable Disk Drive's state.</param>
    internal readonly record struct Snapshot(
        State State,
        byte[] Ram,
        Trs80Model100Cassette.Snapshot Cassette,
        Pio8155.Snapshot Pio,
        Uart6402.Snapshot Uart,
        Rtc1990.Snapshot Clock,
        Trs80Model100Lcd.Snapshot Lcd,
        Trs80Model100Keyboard.Snapshot Keyboard,
        TpddDrive.Snapshot Tpdd);
}
