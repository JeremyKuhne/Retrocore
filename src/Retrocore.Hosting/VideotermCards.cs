// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The Videoterm's saved name, action and row, for the II and II Plus.
/// </summary>
internal static class VideotermCards
{
    /// <summary>
    ///  The card as a saved machine keeps it.
    /// </summary>
    internal const string Saved = "videoterm";

    /// <summary>
    ///  The hardware action that puts the card in.
    /// </summary>
    internal const string Add = "addVideoterm";

    /// <summary>
    ///  Gets the card's row.
    /// </summary>
    /// <returns>The row.</returns>
    internal static HardwareRow Row() => new(
        "slot3",
        "Slot 3",
        "Videx Videoterm",
        "Videx's 80-column card, with lowercase. PR#3 turns it on, and the monitor shows it while the Apple is in text mode; "
            + "Control-Z 1, printed, goes back to 40 columns, as Control-Reset does on a II Plus. Control-A turns lowercase "
            + "on and off. The launch's videoterm installs it; Remove Card takes it out.",
        [],
        ["removeCard"]);
}
