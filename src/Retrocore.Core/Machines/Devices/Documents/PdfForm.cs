// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Sheets as the pages of a PDF file, with their dots.
/// </summary>
internal sealed class PdfForm : IPageForm
{
    private readonly PdfPageWriter _writer = new();
    private readonly List<byte> _added = [];

    /// <inheritdoc/>
    public bool IsRewritten => false;

    /// <inheritdoc/>
    public void Add(PrintedSheet sheet) => _added.AddRange(_writer.WritePage(sheet));

    /// <inheritdoc/>
    public byte[] Take()
    {
        byte[] bytes = [.. _added];
        _added.Clear();
        return bytes;
    }

    /// <inheritdoc/>
    public byte[] TakeWith(IReadOnlyList<PrintedSheet> sheets)
    {
        PdfPageWriter writer = _writer.Copy();
        List<byte> bytes = [.. _added];
        foreach (PrintedSheet sheet in sheets) { bytes.AddRange(writer.WritePage(sheet)); }
        return [.. bytes];
    }
}
