// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  What a printer has printed, for a file of any of the forms that it can have.
/// </summary>
/// <remarks>
///  <para>
///   A job starts with the printer and ends when its file is ejected, as if the paper were taken away. All of it goes
///   into each file that is named meanwhile, so that pages in one form can be had in another.
///  </para>
/// </remarks>
public interface IPrintJob
{
    /// <summary>
    ///  Gets whether the job's printer is still working.
    /// </summary>
    bool IsPrinting { get; }

    /// <summary>
    ///  Gets the characters that the printer was sent since the last file that has them all was closed.
    /// </summary>
    ReadOnlySpan<byte> Unsaved { get; }

    /// <summary>
    ///  Gets whether a file is written again as a whole for each page, since nothing can be added at its end.
    /// </summary>
    /// <param name="format">The file's format, as its extension names it, such as <c>DOCX</c>.</param>
    /// <returns>Whether it is.</returns>
    bool IsRewritten(string format);

    /// <summary>
    ///  Gets a file's contents for the job so far. What is printed from then on goes on in it once it is attached.
    /// </summary>
    /// <param name="format">The file's format.</param>
    /// <returns>The contents.</returns>
    byte[] Save(string format);

    /// <summary>
    ///  Sends what is printed from now on to the device's file, which has what the last <see cref="Save"/> gave.
    /// </summary>
    void Attach();

    /// <summary>
    ///  Puts the sheets that are still in the printer at the end of the device's file, so that it has
    ///  everything so far. If more is printed, they are replaced by the sheets as they come out in the end.
    /// </summary>
    void Complete();

    /// <summary>
    ///  Notes that the device's file is closed.
    /// </summary>
    /// <param name="isSaved">Whether it has everything so far.</param>
    void Close(bool isSaved);

    /// <summary>
    ///  Moves the printer's paper to the start of the next page that nothing is printed on.
    /// </summary>
    void StartNextPage();

    /// <summary>
    ///  Ends the job: the paper is taken out of the printer.
    /// </summary>
    void End();
}
