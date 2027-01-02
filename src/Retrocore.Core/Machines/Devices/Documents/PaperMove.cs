// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  What a printer's owner does with its paper between characters.
/// </summary>
public enum PaperMove
{
    /// <summary>
    ///  Takes the paper out (<see cref="IPagePrinter.TakePaper"/>).
    /// </summary>
    TakePaper,

    /// <summary>
    ///  Moves it to the start of the next page (<see cref="IPagePrinter.StartNextPage"/>).
    /// </summary>
    StartNextPage,

    /// <summary>
    ///  Tears off the sheets that have passed the head (<see cref="IPagePrinter.TearOff"/>).
    /// </summary>
    TearOff,

    /// <summary>
    ///  Has pages start at the perforation (<see cref="IPagePrinter.StartsAtPerforation"/>).
    /// </summary>
    StartAtPerforation,

    /// <summary>
    ///  Has pages start below the perforation (<see cref="IPagePrinter.StartsAtPerforation"/>).
    /// </summary>
    StartBelowPerforation
}
