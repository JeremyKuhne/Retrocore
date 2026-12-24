// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Sheets as plain text, in UTF-8, with a form feed after each.
/// </summary>
/// <remarks>
///  <para>
///   Each line is where it was printed, with blanks and blank lines before it. What is bold, underlined or a picture
///   isn't in it.
///  </para>
/// </remarks>
internal sealed class TextForm : IPageForm
{
    private readonly StringBuilder _added = new();

    /// <inheritdoc/>
    public bool IsRewritten => false;

    /// <inheritdoc/>
    public void Add(PrintedSheet sheet)
    {
        PrintedPage page = PrintedPage.Read(sheet);
        int pitch = PrintedLayout.LinePitch([page]);
        int usual = sheet.Format.RowsPerInch / 6;
        if (pitch % usual == 0) { pitch = usual; }

        // The first line of a sheet that is loaded or fed to is half an inch from its top.
        int row = page.Lines.Count == 0 ? 0 : Math.Min(page.Lines[0].Row, sheet.Format.RowsPerInch / 2) - pitch;
        foreach (PrintedLine line in page.Lines)
        {
            _added.Append('\n', Math.Max(0, ((line.Row - row + (pitch / 2)) / pitch) - 1));
            row = line.Row;
            int column = sheet.Format.LeftEdge;
            foreach (PrintedText character in line.Characters)
            {
                _added.Append(' ', Math.Max(0, (character.Column - column + (character.Pitch / 2)) / character.Pitch));
                _added.Append(character.Character.ToString());
                column = character.Column + character.Width;
            }

            _added.Append('\n');
        }

        _added.Append('\f');
    }

    /// <inheritdoc/>
    public byte[] Take()
    {
        byte[] bytes = Encoding.UTF8.GetBytes(_added.ToString());
        _added.Clear();
        return bytes;
    }

    /// <inheritdoc/>
    public byte[] TakeWith(IReadOnlyList<PrintedSheet> sheets)
    {
        foreach (PrintedSheet sheet in sheets) { Add(sheet); }
        return Take();
    }
}
