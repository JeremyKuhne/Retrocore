// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A printer that prints on sheets of paper, as its owner sees it: characters go in, and the sheets come out.
/// </summary>
public interface IPagePrinter
{
    /// <summary>
    ///  Gets what the sheets are.
    /// </summary>
    PaperFormat Paper { get; }

    /// <summary>
    ///  Gets the sheets that haven't come out, to the one at the head or the last one that is printed on: null for one
    ///  with nothing on it.
    /// </summary>
    IReadOnlyList<PrintedSheet?> LoadedSheets { get; }

    /// <summary>
    ///  Gets how far the head's top pin is from the top edge of the first of those, in the paper's steps.
    /// </summary>
    long HeadPosition { get; }

    /// <summary>
    ///  Gets or sets whether it prints as fast as characters come, and not at its own speed.
    /// </summary>
    bool IsInstant { get; set; }

    /// <summary>
    ///  Gets or sets whether Word documents have every line where it was printed (<see cref="Documents.PrinterJob.KeepsLines"/>).
    /// </summary>
    bool KeepsLines { get; set; }

    /// <summary>
    ///  Prints characters at once.
    /// </summary>
    /// <param name="characters">The characters.</param>
    void Print(ReadOnlySpan<byte> characters);

    /// <summary>
    ///  Prints what the printer has gathered of a line, takes the paper out, and loads new paper. The sheets up to the
    ///  last one that is printed on or has passed the head come out.
    /// </summary>
    void TakePaper();
}
