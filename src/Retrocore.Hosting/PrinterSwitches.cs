// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  How a launch sets a printer up.
/// </summary>
/// <param name="FeedsAfterReturn">
///  Whether it feeds the paper after each carriage return, if it has a switch for that.
/// </param>
/// <param name="IsInstant">Whether it prints as fast as characters come.</param>
/// <param name="KeepsLines">Whether its Word documents have every line where it was printed.</param>
/// <param name="Density">
///  How many characters it prints to the inch, for a printer that has a knob for it (<see cref="LaunchPrinter.Density"/>).
/// </param>
/// <param name="StartsAtPerforation">
///  Whether pages start with the head at the perforation, and not at the margin below it.
/// </param>
/// <param name="EmbedsCompleteFonts">
///  Whether its Word documents have the printer's fonts complete, and not only what their text uses of them.
/// </param>
internal readonly record struct PrinterSwitches(
    bool FeedsAfterReturn,
    bool IsInstant,
    bool KeepsLines,
    double Density,
    bool StartsAtPerforation,
    bool EmbedsCompleteFonts = false);
