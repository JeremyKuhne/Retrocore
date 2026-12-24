// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A file's contents for a printer's sheets.
/// </summary>
internal interface IPageForm
{
    /// <summary>
    ///  Gets whether <see cref="Take"/> gives the whole file each time, and not what comes after the last.
    /// </summary>
    bool IsRewritten { get; }

    /// <summary>
    ///  Adds a sheet.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    void Add(PrintedSheet sheet);

    /// <summary>
    ///  Gets the file's contents.
    /// </summary>
    /// <returns>All of them or those that were added since the last time, as <see cref="IsRewritten"/> says.</returns>
    byte[] Take();

    /// <summary>
    ///  Gets the file's contents as <see cref="Take"/> does, with the sheets that are still in the printer at the end.
    /// </summary>
    /// <param name="sheets">The sheets, which aren't added: the next contents are without them.</param>
    /// <returns>The contents.</returns>
    byte[] TakeWith(IReadOnlyList<PrintedSheet> sheets);
}
