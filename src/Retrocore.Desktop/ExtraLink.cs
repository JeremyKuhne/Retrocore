// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A link to one or more of the things that go with a title: each cheat sheet and manual by its name, and the pictures
///  of each kind together.
/// </summary>
/// <param name="Icon">Its Codicon.</param>
/// <param name="Text">Its text.</param>
/// <param name="Extras">What it opens.</param>
internal sealed record ExtraLink(string Icon, string Text, IReadOnlyList<TitleExtra> Extras)
{
    // More than any title needs. Each is a button, and a library can be anyone's.
    private const int MostLinks = 50;

    /// <summary>
    ///  Gets the links for what goes with a title, at most 50 of them.
    /// </summary>
    /// <param name="extras">What goes with it.</param>
    /// <returns>The links, the cheat sheets first and the pictures last.</returns>
    internal static IReadOnlyList<ExtraLink> Of(IReadOnlyList<TitleExtra> extras) =>
    [
        .. Every(extras).Take(MostLinks)
    ];

    private static IEnumerable<ExtraLink> Every(IReadOnlyList<TitleExtra> extras) =>
    [
        .. extras.Where(extra => extra.Type != ExtraType.Picture)
            .OrderBy(extra => extra.Kind != LibraryExtras.CheatSheet)
            .Select(extra => extra.Type == ExtraType.Pdf
            ? new ExtraLink("file-pdf", $"{extra.Name} (PDF)", [extra])
            : new ExtraLink("file-text", extra.Name, [extra])),
        .. extras.Where(extra => extra.Type == ExtraType.Picture)
            .GroupBy(extra => extra.Kind)
            .Select(kind => new ExtraLink("file-media", TextOf(kind.Key, [.. kind]), [.. kind]))
    ];

    /// <summary>
    ///  Makes the link's button.
    /// </summary>
    /// <returns>The button.</returns>
    internal FlatButton Button()
    {
        TextBlock label = new TextBlock
        {
            Text = Text, FontSize = 12, VerticalAlignment = VerticalAlignment.Center
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        FlatButton button = new(
            new StackPanel
            {
                Orientation = Orientation.Horizontal, Spacing = 5, Children = { Codicon.Create(Icon), label }
            },
            Text,
            rest: null,
            Palette.ToolbarHover)
        {
            Padding = new Thickness(5, 2), CornerRadius = new CornerRadius(3)
        };

        if (Extras is [{ } only]) { ToolTip.SetTip(button, only.Path); }
        return button;
    }

    private static string TextOf(string kind, TitleExtra[] pictures) => (pictures.Length, kind) switch
    {
        (1, _) => pictures[0].Name,
        (_, "box") => $"{pictures.Length:N0} box pictures",
        (_, "manual") => $"{pictures.Length:N0} manual pages",
        _ => $"{pictures.Length:N0} {kind}s"
    };
}
