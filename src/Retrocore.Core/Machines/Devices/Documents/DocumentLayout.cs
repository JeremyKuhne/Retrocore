// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A document made of a printer's pages, before it is written in a file's format.
/// </summary>
/// <param name="Format">The paper.</param>
/// <param name="Left">The column of the left margin.</param>
/// <param name="Right">The column of the right margin.</param>
/// <param name="Top">The row where a page's first line starts.</param>
/// <param name="Bottom">The row that a page's lines go to.</param>
/// <param name="Paragraphs">What is in it.</param>
internal sealed record DocumentLayout(
    PaperFormat Format,
    int Left,
    int Right,
    int Top,
    int Bottom,
    IReadOnlyList<DocumentParagraph> Paragraphs);
