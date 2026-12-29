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
    ///  Gets how far the head is from the top edge of the first of those, in the paper's steps.
    /// </summary>
    long HeadPosition { get; }

    /// <summary>
    ///  Gets or sets whether it prints as fast as characters come, and not at its own speed.
    /// </summary>
    bool IsInstant { get; set; }

    /// <summary>
    ///  Gets whether the printer is still processing queued characters or moving its mechanism.
    /// </summary>
    bool IsPrinting { get; }

    /// <summary>
    ///  Gets or sets whether Word documents have every line where it was printed (<see cref="Documents.PrinterJob.KeepsLines"/>).
    /// </summary>
    bool KeepsLines { get; set; }

    /// <summary>
    ///  Gets or sets whether Word documents have the printer's fonts complete, and not only what their text uses of them
    ///  (<see cref="Documents.PrinterJob.EmbedsCompleteFonts"/>).
    /// </summary>
    bool EmbedsCompleteFonts { get; set; }

    /// <summary>
    ///  Gets or sets whether a page starts with the head at the perforation above its sheet, for a program that leaves the
    ///  margin at the top itself, and not below it, where the printer's paper is loaded otherwise.
    /// </summary>
    bool StartsAtPerforation { get; set; }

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

    /// <summary>
    ///  Prints what the printer has gathered of a line, and moves the paper to the start of the next page, as its owner
    ///  does with the knob: on the first sheet from the head's on that nothing is printed on. That is the top of the page
    ///  for the printer too.
    /// </summary>
    void StartNextPage();

    /// <summary>
    ///  Tears off the sheets that have passed the head, as the printer does by itself when nothing has come for a second.
    /// </summary>
    void TearOff();
}
