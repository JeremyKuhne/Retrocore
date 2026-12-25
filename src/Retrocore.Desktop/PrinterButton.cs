// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A printer's icon in the activity bar, below the drives': a click shows its paper, and a right-click opens its menu.
///  It is faint while the machine is off.
/// </summary>
internal sealed class PrinterButton : Button
{
    private readonly Control _icon = Codicon.Create("printer", Palette.ActivityEmpty, 24);
    private string? _color;
    private string? _said;

    /// <summary>
    ///  Creates the icon.
    /// </summary>
    /// <param name="pane">The machine's pane, which acts on the printer.</param>
    /// <param name="host">The machine.</param>
    /// <param name="printer">The printer.</param>
    internal PrinterButton(MachinePane pane, MachineHost host, DeviceState printer)
    {
        Printer = printer;
        _icon.HorizontalAlignment = HorizontalAlignment.Center;
        _icon.VerticalAlignment = VerticalAlignment.Center;
        Content = new Panel { Width = 48, Height = 48, Children = { _icon } };
        Width = 48;
        Height = 48;
        Padding = new Thickness(0);
        Background = Brushes.Transparent;
        BorderThickness = new Thickness(0);
        CornerRadius = new CornerRadius(0);
        Click += (_, _) =>
        {
            // The keyboard is the machine's again when the paper's window is left.
            pane.BackToScreen();
            pane.ShowPaper(host, Printer.Id);
        };

        ContextRequested += (_, e) =>
        {
            // The keyboard goes back to where it was as the menu closes, so to a running machine, not to this.
            if (pane.PrinterMenu(host, Printer.Id) is { } menu)
            {
                pane.BackToScreen();
                menu.Open(this);
            }

            e.Handled = true;
        };
    }

    /// <summary>
    ///  Gets the printer as last shown.
    /// </summary>
    internal DeviceState Printer { get; private set; }

    /// <summary>
    ///  Shows the printer as it is now.
    /// </summary>
    /// <param name="printer">The printer.</param>
    /// <param name="running">Whether the machine is on.</param>
    internal void Show(DeviceState printer, bool running)
    {
        Printer = printer;
        string color = running ? Palette.ActivityInactive : Palette.ActivityEmpty;
        if (_color != color)
        {
            _color = color;
            Codicon.Recolour(_icon, color);
        }

        string said = string.IsNullOrEmpty(printer.Summary) ? printer.Info.Name : $"{printer.Info.Name}: {printer.Summary}";
        if (_said == said) { return; }
        _said = said;
        AutomationProperties.SetName(this, said);
        Tip.Set(this, $"{Tip.Escape(said)}\n\nClick to show its paper.");
    }
}
