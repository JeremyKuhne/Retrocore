// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A look at a printer's paper as it is printed on: the job's sheets that have come out, and those still in the printer.
/// </summary>
/// <remarks>
///  <para>
///   The sheets that have come out are kept here for as long as somebody looks, since the printer keeps only the
///   characters. Everything is read while the printer isn't running, as the sheets in it still change.
///  </para>
/// </remarks>
public sealed class PaperWatch
{
    private readonly PrinterJob _job;
    private readonly IPagePrinter _printer;
    private readonly List<PrintedSheet> _out;

    /// <summary>
    ///  Starts to look.
    /// </summary>
    /// <param name="job">The printer's job.</param>
    /// <param name="printer">The printer.</param>
    /// <param name="sheets">The job's sheets that have come out already.</param>
    internal PaperWatch(PrinterJob job, IPagePrinter printer, IEnumerable<PrintedSheet> sheets)
    {
        _job = job;
        _printer = printer;
        _out = [.. sheets];
    }

    /// <summary>
    ///  Gets what the sheets are.
    /// </summary>
    public PaperFormat Paper => _printer.Paper;

    /// <summary>
    ///  Gets the sheets from the job's first to the one at the head or the last one that is printed on: null for one in
    ///  the printer with nothing on it yet.
    /// </summary>
    public IReadOnlyList<PrintedSheet?> Sheets => [.. _out, .. _printer.LoadedSheets];

    /// <summary>
    ///  Gets how far the head's top pin is from the first sheet's top edge, in the paper's steps.
    /// </summary>
    public long HeadPosition => ((long)_out.Count * Paper.SheetSteps) + _printer.HeadPosition;

    /// <summary>
    ///  Looks no more.
    /// </summary>
    public void Stop() => _job.Forget(this);

    /// <summary>
    ///  Adds a sheet that has come out.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    internal void Add(PrintedSheet sheet) => _out.Add(sheet);

    /// <summary>
    ///  Lets go of the sheets of a job that has ended.
    /// </summary>
    internal void Clear() => _out.Clear();
}
