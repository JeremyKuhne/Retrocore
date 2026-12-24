// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal sealed partial class FlowingLayout
{
    /// <summary>
    ///  Lines that were a paragraph, or one that is kept.
    /// </summary>
    /// <param name="Lines">The lines.</param>
    /// <param name="Body">The column where they start, the first one aside.</param>
    /// <param name="End">The column that they go to.</param>
    /// <param name="IsJustified">Whether the program filled them up to there with blanks.</param>
    private sealed record Paragraph(List<PrintedLine> Lines, int Body, int End, bool IsJustified);
}
