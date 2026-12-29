// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Sheets as a Word document.
/// </summary>
/// <param name="format">The paper.</param>
/// <param name="fonts">The printer's characters, by the numbers of its faces.</param>
/// <param name="keepsLines">Whether every line stays where it was printed.</param>
/// <param name="embedsCompleteFonts">
///  Whether the fonts in the document are complete, and not only what its text uses of them.
/// </param>
internal sealed class WordForm(
    PaperFormat format,
    IReadOnlyList<PrinterFont> fonts,
    bool keepsLines,
    bool embedsCompleteFonts) : IPageForm
{
    private readonly List<PrintedPage> _pages = [];

    /// <inheritdoc/>
    public bool IsRewritten => true;

    /// <inheritdoc/>
    public void Add(PrintedSheet sheet) => _pages.Add(PrintedPage.Read(sheet));

    /// <inheritdoc/>
    public byte[] Take() => Write(_pages);

    /// <inheritdoc/>
    public byte[] TakeWith(IReadOnlyList<PrintedSheet> sheets) =>
        Write([.. _pages, .. sheets.Select(PrintedPage.Read)]);

    private byte[] Write(List<PrintedPage> printed)
    {
        // Paper that was only fed out at the end isn't in the document.
        PrintedPage[] pages = [.. printed.Take(printed.FindLastIndex(page => !page.IsBlank) + 1)];
        if (pages.Length == 0) { pages = [new(format, [], [])]; }
        DocumentLayout layout = keepsLines ? PrintedLayout.Lay(format, pages) : FlowingLayout.Lay(format, pages);
        return WordDocument.Write(layout, fonts, embedsCompleteFonts);
    }
}
