// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The drop-down of the forms that a file can show in: what its type says, a listing, text, hex or instructions.
/// </summary>
internal sealed class FormChoice : ComboBox
{
    private static readonly (FilePreviewKind? Kind, string Name, string Tip)[] s_forms =
    [
        (null, "Auto", "The form that the file's type says"),
        (FilePreviewKind.Listing, "Source", "A BASIC program's listing"),
        (FilePreviewKind.Text, "Text", "The file as text"),
        (FilePreviewKind.Bytes, "Hex", "The file's bytes"),
        (FilePreviewKind.Code, "Disassembly", "The file as the machine's instructions")
    ];

    private readonly ComboBoxItem[] _forms =
    [
        .. s_forms.Select(form =>
        {
            ComboBoxItem item = new() { Content = form.Name };
            ToolTip.SetTip(item, form.Tip);
            return item;
        })
    ];

    private bool _isPainting;

    /// <summary>
    ///  Makes it, with all the forms.
    /// </summary>
    internal FormChoice()
    {
        Width = 150;
        MinHeight = 24;
        Height = 24;
        Padding = new Thickness(6, 0, 0, 0);
        FontSize = 12;
        CornerRadius = new CornerRadius(2);
        VerticalAlignment = VerticalAlignment.Center;
        VerticalContentAlignment = VerticalAlignment.Center;
        ItemsSource = _forms;
        AutomationProperties.SetName(this, "Show As");
        ToolTip.SetTip(this, "Show as");
        SelectionChanged += (_, _) =>
        {
            if (!_isPainting && SelectedIndex is >= 0 and int at) { Chosen?.Invoke(this, s_forms[at].Kind); }
        };
    }

    /// <summary>
    ///  Raised with the form that was chosen, or null for what the file's type says.
    /// </summary>
    internal event EventHandler<FilePreviewKind?>? Chosen;

    /// <inheritdoc/>
    protected override Type StyleKeyOverride => typeof(ComboBox);

    /// <summary>
    ///  Shows which forms the file has, with what Auto comes to.
    /// </summary>
    /// <param name="auto">The form that its type says, or null when that isn't known.</param>
    /// <param name="hasCode">Whether it can be instructions.</param>
    /// <param name="chosen">The form chosen, which shows where the file has it.</param>
    internal void Paint(FilePreviewKind? auto, bool hasCode, FilePreviewKind? chosen)
    {
        _isPainting = true;
        int selected = 0;
        for (int index = 0; index < s_forms.Length; index++)
        {
            (FilePreviewKind? kind, string name, _) = s_forms[index];
            bool fits = kind switch
            {
                FilePreviewKind.Listing => auto == FilePreviewKind.Listing,
                FilePreviewKind.Code => hasCode,
                _ => true
            };

            _forms[index].IsEnabled = fits;
            if (kind is null && auto is { } made)
            {
                name = $"Auto ({s_forms.First(form => form.Kind == made).Name})";
            }

            _forms[index].Content = name;
            if (fits && kind == chosen) { selected = index; }
        }

        // Chosen again, as what is in its box is otherwise the name from before.
        SelectedIndex = -1;
        SelectedIndex = selected;
        _isPainting = false;
    }
}
