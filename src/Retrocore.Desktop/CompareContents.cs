// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  What a row of a comparison holds on both images, lined up in one of the forms that a preview has.
/// </summary>
/// <param name="Document">The two, lined up.</param>
/// <param name="Blocks">The bytes they are made of.</param>
/// <param name="Auto">The form that the files' types say, or null for what is only bytes, as sectors are.</param>
/// <param name="HasCode">Whether they can be instructions.</param>
/// <param name="IsCut">Whether only the start of a long one is there.</param>
internal sealed record CompareContents(DiffDocument Document, IReadOnlyList<CompareBlock> Blocks, FilePreviewKind? Auto, bool HasCode, bool IsCut = false)
{
    /// <summary>
    ///  Reads both.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="form">The form, or null for what the files' types say. One that they don't have is so too.</param>
    /// <param name="countsSpaces">Whether lines differ that only have other spaces.</param>
    /// <param name="findsMoves">Whether to look for lines that moved.</param>
    /// <returns>What they hold.</returns>
    internal static CompareContents Read(CompareRow row, FilePreviewKind? form, bool countsSpaces, bool findsMoves)
    {
        IReadOnlyList<CompareBlock> blocks = row.Read();
        if (row.Volumes is not { } volumes || blocks is not [var block])
        {
            return new(DiffDocument.OfBytes(blocks), blocks, Auto: null, HasCode: false);
        }

        ComparedFile? first = ComparedFile.Of(volumes.First.FileSystem, row.First, block.First);
        ComparedFile? second = ComparedFile.Of(volumes.Second.FileSystem, row.Second, block.Second);
        ComparedFile[] sides = [.. new[] { first, second }.OfType<ComparedFile>()];
        FilePreview[] previews = [.. sides.Select(side => side.Preview(kind: null))];

        // A file that doesn't read has no text to show.
        bool isUnread = (row.First is not null && first is null) || (row.Second is not null && second is null);
        bool hasCode = sides.Length != 0 && sides.All(side => CodeListing.Knows(side.FileSystem, side.File));
        FilePreviewKind auto = previews.Length == 0 || isUnread || previews.Any(preview => preview.Kind == FilePreviewKind.Bytes)
            ? FilePreviewKind.Bytes
            : previews.All(preview => preview.Kind == previews[0].Kind) ? previews[0].Kind : FilePreviewKind.Text;

        FilePreviewKind kind = isUnread || form is null or FilePreviewKind.Listing || (form == FilePreviewKind.Code && !hasCode) ? auto : form.Value;
        if (kind == FilePreviewKind.Bytes)
        {
            // One that isn't there has the addresses of the other.
            long ours = first?.Address ?? second?.Address ?? 0;
            return new(DiffDocument.OfBytes(blocks, ours, second?.Address ?? ours), blocks, isUnread ? null : auto, hasCode);
        }

        // A program and a text file show as the listing and the text, unless text is asked for.
        if (kind == form) { previews = [.. sides.Select(side => side.Preview(kind))]; }
        FilePreview none = new(kind, "");
        bool isCut = previews.Any(preview => preview.Text.Length > MediaWindow.LongestPreview)
            || sides.Any(side => side.Contents.Length > MediaItem.LongestPreview);

        FilePreview one = first is null ? none : Start(previews[0]);
        FilePreview other = second is null ? none : Start(previews[^1]);
        DiffDocument document = kind switch
        {
            FilePreviewKind.Listing => DiffDocument.OfListings(one, other, countsSpaces, findsMoves),
            FilePreviewKind.Code => DiffDocument.OfCode(one.Text, other.Text, findsMoves),
            _ => DiffDocument.OfText(one.Text, other.Text, countsSpaces, findsMoves)
        };

        return new(document, blocks, auto, hasCode, isCut);

        static FilePreview Start(FilePreview preview) => preview.Text.Length <= MediaWindow.LongestPreview
            ? preview
            : preview with
            {
                Text = preview.Text[..MediaWindow.LongestPreview]
            };
    }
}
