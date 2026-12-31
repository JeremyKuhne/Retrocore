// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Media;
using AvaloniaEdit.CodeCompletion;
using AvaloniaEdit.Document;
using AvaloniaEdit.Editing;
using Retrocore.Basic;

namespace Retrocore.Desktop;

/// <summary>
///  One row of what the BASIC editor suggests.
/// </summary>
/// <param name="item">What it is.</param>
/// <param name="scale">The zoom, as its window isn't zoomed with the editor.</param>
internal sealed class BasicSuggestion(BasicCompletion item, double scale) : ICompletionData
{
    /// <inheritdoc/>
    public IImage? Image => null;

    /// <inheritdoc/>
    public string Text => item.Text;

    /// <inheritdoc/>
    public object Content
    {
        get
        {
            DockPanel row = new();
            row.Children.Add(new TextBlock { Text = item.Text, FontFamily = MediaWindow.Fixed, FontSize = 13 * scale });
            if (item.Detail is { } detail)
            {
                row.Children.Add(new TextBlock
                {
                    Text = detail,
                    FontSize = 12 * scale,
                    Margin = new(12 * scale, 0, 0, 0),
                    TextTrimming = TextTrimming.CharacterEllipsis,
                }.Themed(TextBlock.ForegroundProperty, Palette.Dim));
            }

            return row;
        }
    }

    /// <inheritdoc/>
    public object? Description
    {
        get
        {
            if (item.Help is not { } help) { return null; }

            // How the word is written comes first, between fences, and its * and \ are BASIC's: the rest is text too.
            string[] lines =
            [
                .. help.Split('\n')
                    .Where(line => !line.StartsWith("```", StringComparison.Ordinal))
                    .Select((line, index) => index == 0 ? $"`{Plain(line)}`" : Plain(line))
            ];

            return new LayoutTransformControl
            {
                LayoutTransform = new ScaleTransform(scale, scale),
                Child = new Border { Width = 380, Padding = new(6, 4), Child = Tip.Render(string.Join('\n', lines)) },
            };
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   PR is more likely the start of PRINT than of PR#.
    ///  </para>
    /// </remarks>
    public double Priority => item.Text.All(char.IsAsciiLetter) ? 1 : 0;

    /// <inheritdoc/>
    public void Complete(TextArea textArea, ISegment completionSegment, EventArgs insertionRequestEventArgs) =>
        textArea.Document.Replace(completionSegment, item.Text);

    private static string Plain(string text) =>
        text.Replace(@"\", @"\\", StringComparison.Ordinal).Replace("*", @"\*", StringComparison.Ordinal);
}
