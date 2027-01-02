// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Media;
using Avalonia.Styling;

namespace Retrocore.Desktop;

/// <summary>
///  The edge and corners of the windows that menus, tooltips and drop-down lists are.
/// </summary>
/// <remarks>
///  <para>
///   The swap chain the windows are drawn through on Windows with low-latency drawing on has no transparency, so a rounded
///   corner a popup draws for itself has the window's own black behind it. With it on or off, Windows 11 rounds and edges the popup's window instead, and
///   on Windows 10, which has no rounded windows, the corners are square.
///  </para>
/// </remarks>
internal static partial class PopupFrame
{
    // DwmSetWindowAttribute's attributes, and the smaller of its two corner sizes, which Windows gives its own menus
    // and tooltips.
    private const uint CornerPreference = 33;
    private const uint BorderColour = 34;
    private const uint RoundSmall = 3;

    private static readonly bool s_windowsDraws = OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22000);

    /// <summary>
    ///  Gets the radius of the corners a popup draws for itself.
    /// </summary>
    internal static CornerRadius Radius { get; } = new(OperatingSystem.IsWindows() ? 0 : 5);

    /// <summary>
    ///  Gets the edge a popup draws for itself.
    /// </summary>
    internal static Thickness Edge { get; } = new(s_windowsDraws ? 0 : 1);

    /// <summary>
    ///  Gives the theme's popups these edges and corners.
    /// </summary>
    /// <param name="application">The application.</param>
    internal static void Install(Application application)
    {
        if (!OperatingSystem.IsWindows()) { return; }

        application.Resources["OverlayCornerRadius"] = Radius;
        Style tips = new(x => x.OfType<ToolTip>());
        tips.Setters.Add(new Setter(TemplatedControl.CornerRadiusProperty, Radius));
        application.Styles.Add(tips);
        if (!s_windowsDraws) { return; }

        application.Resources["ToolTipBorderThemeThickness"] = Edge;
        application.Resources["MenuFlyoutPresenterBorderThemeThickness"] = Edge;
        application.Resources["ComboBoxDropdownBorderThickness"] = Edge;

        // The window exists by the time its template is applied, and isn't shown yet.
        TemplatedControl.TemplateAppliedEvent.AddClassHandler<PopupRoot>((root, _) => Round(root));
    }

    private static void Round(PopupRoot root)
    {
        if (root.TryGetPlatformHandle() is not { Handle: not 0 } window) { return; }
        uint corners = RoundSmall;
        _ = DwmSetWindowAttribute(window.Handle, CornerPreference, in corners, sizeof(uint));
        if (root.TryFindResource(Palette.MenuBorder, root.ActualThemeVariant, out object? brush) && brush is ISolidColorBrush solid)
        {
            Color edge = solid.Color;
            uint colour = (uint)(edge.R | (edge.G << 8) | (edge.B << 16));
            _ = DwmSetWindowAttribute(window.Handle, BorderColour, in colour, sizeof(uint));
        }
    }

    [LibraryImport("dwmapi.dll")]
    private static partial int DwmSetWindowAttribute(nint window, uint attribute, in uint value, uint size);
}