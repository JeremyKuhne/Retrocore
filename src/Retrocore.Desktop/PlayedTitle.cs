// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The library's title that the machine shown was started from, with what goes with it.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Id">The title's id.</param>
/// <param name="Name">The title's name.</param>
/// <param name="Extras">What goes with the title and with the release that was started.</param>
/// <param name="Sheets">The names and texts of its cheat sheets, or of the first of many.</param>
internal sealed record PlayedTitle(
    MediaLibrary Library,
    string Id,
    string Name,
    IReadOnlyList<TitleExtra> Extras,
    IReadOnlyList<(string Name, string Text)> Sheets)
{
    // The most cheat sheets that show at once, as a library can be anyone's.
    private const int MostSheets = 5;

    /// <summary>
    ///  Gets what goes with it that is only linked to: all but the cheat sheets shown.
    /// </summary>
    internal IReadOnlyList<TitleExtra> Linked =>
    [
        .. Extras.Where(extra => extra.Kind != LibraryExtras.CheatSheet),
        .. Extras.Where(extra => extra.Kind == LibraryExtras.CheatSheet).Skip(MostSheets)
    ];

    /// <summary>
    ///  Finds the title that a machine was started from. It reads files, so not on the UI thread.
    /// </summary>
    /// <param name="machine">The machine file.</param>
    /// <returns>The title, or null when the machine is of none or no library here has it.</returns>
    internal static PlayedTitle? Find(string machine)
    {
        MachineTitle? from;
        List<MediaLibrary> libraries;
        try
        {
            from = MachineFile.Read(machine).Title;
            if (from is null) { return null; }
            libraries = TitlesLocation.Libraries(root: null, []);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return null;
        }

        // A title copied between libraries has the same id in both.
        foreach (MediaLibrary library in libraries.OrderBy(library => library.Name != from.Library))
        {
            JsonObject? title;
            try
            {
                title = LibraryFile.Load(Path.Join(library.Root, MediaLibrary.FileName))?.Titles
                    .Find(title => string.Equals(LibraryTitles.Text(title, "id"), from.Id, StringComparison.OrdinalIgnoreCase));
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                continue;
            }

            if (title is not null) { return Of(library, title, from.Release); }
        }

        return null;
    }

    private static PlayedTitle Of(MediaLibrary library, JsonObject title, string release)
    {
        // The other releases' are for other machines.
        List<TitleExtra> extras =
        [
            .. LibraryTitles.Extras(title)
                .Concat(LibraryTitles.Releases(title)
                    .Where(each => string.Equals(LibraryTitles.Text(each, "id"), release, StringComparison.OrdinalIgnoreCase))
                    .SelectMany(LibraryTitles.Extras))
                .Select(extra => new TitleExtra(library, extra, Edition: null))
                .Where(extra => extra.Type is not null)
        ];

        List<(string, string)> sheets = [];
        foreach (TitleExtra sheet in extras.Where(extra => extra.Kind == LibraryExtras.CheatSheet).Take(MostSheets))
        {
            string text;
            try
            {
                text = ExtraView.ReadText(sheet);
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                text = MarkdownView.Escape($"It can't be read. {exception.Message}");
            }

            sheets.Add((sheet.Name, text));
        }

        return new(library, LibraryTitles.Text(title, "id") ?? "", LibraryTitles.Text(title, "name") ?? "", extras, sheets);
    }

    /// <summary>
    ///  Adds a picture of the machine's screen to the title. It writes files, so not on the UI thread.
    /// </summary>
    /// <param name="png">The picture, as a PNG file is.</param>
    /// <exception cref="ArgumentException">The title is gone.</exception>
    /// <exception cref="InvalidOperationException">The library is read-only or of a newer format.</exception>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal void AddScreenshot(byte[] png) => AddScreenshot(Library, Id, png);

    /// <summary>
    ///  Keeps a picture of the screen with a title, in its library. It writes files, so not on the UI thread.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="title">The title's id.</param>
    /// <param name="png">The picture.</param>
    /// <inheritdoc cref="AddScreenshot(byte[])" path="/exception"/>
    internal static void AddScreenshot(MediaLibrary library, string title, byte[] png)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-").FullName;
        try
        {
            // The library copies it, with a number where the title has one of the name already.
            string file = Path.Join(folder, "Screen.png");
            File.WriteAllBytes(file, png);
            new LibraryExtras(library).Add(title, [file], "screenshot", name: null, origin: null, from: null);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
