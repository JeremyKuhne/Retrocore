// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Avalonia.Controls;
using Avalonia.Input;

namespace Retrocore.Desktop;

/// <summary>
///  The app's own shortcuts as each system has them. They are written with Ctrl, and on a Mac the Command key does what
///  Ctrl does, and is what menus and tooltips name. Ctrl still works there too. The machines' keys don't come through
///  here: Ctrl is theirs on every system.
/// </summary>
internal static partial class AppKeys
{
    /// <summary>
    ///  Gets whether this is a Mac.
    /// </summary>
    internal static bool IsMac { get; } = OperatingSystem.IsMacOS();

    /// <param name="e">The key pressed.</param>
    extension(KeyEventArgs e)
    {
        /// <summary>
        ///  Gets the modifiers held, for one of the app's own shortcuts: a Mac's Command as Ctrl.
        /// </summary>
        internal KeyModifiers AppModifiers => Of(e.KeyModifiers, IsMac);
    }

    /// <param name="e">What the pointer did.</param>
    extension(PointerEventArgs e)
    {
        /// <summary>
        ///  Gets the modifiers held, for what the app does with the pointer: a Mac's Command as Ctrl.
        /// </summary>
        internal KeyModifiers AppModifiers => Of(e.KeyModifiers, IsMac);
    }

    /// <summary>
    ///  Gets the modifiers of a shortcut as the app's are written.
    /// </summary>
    /// <param name="modifiers">The modifiers held.</param>
    /// <param name="isMac">Whether it is a Mac, where Command is Ctrl.</param>
    /// <returns>
    ///  The modifiers, with Ctrl in place of Command on a Mac, but for both together, which are the Mac's own.
    /// </returns>
    internal static KeyModifiers Of(KeyModifiers modifiers, bool isMac)
    {
        bool isCommand = isMac && (modifiers & (KeyModifiers.Meta | KeyModifiers.Control)) == KeyModifiers.Meta;
        return isCommand ? (modifiers & ~KeyModifiers.Meta) | KeyModifiers.Control : modifiers;
    }

    /// <summary>
    ///  Gets the keys a menu shows for a shortcut.
    /// </summary>
    /// <param name="keys">The shortcut, written with Ctrl, or a Mac's own with Command, or null for none.</param>
    /// <param name="isMac">Whether it is a Mac.</param>
    /// <returns>The keys, with Command in place of Ctrl on a Mac.</returns>
    internal static KeyGesture? Shown(KeyGesture? keys, bool isMac)
    {
        if (!isMac || keys is null) { return keys; }
        bool isApps = (keys.KeyModifiers & (KeyModifiers.Meta | KeyModifiers.Control)) == KeyModifiers.Control;
        return isApps ? new(keys.Key, (keys.KeyModifiers & ~KeyModifiers.Control) | KeyModifiers.Meta) : keys;
    }

    /// <summary>
    ///  Gets text that names the app's shortcuts as this system has them.
    /// </summary>
    /// <param name="text">The text, such as <c>Save Image (Ctrl+S)</c>.</param>
    /// <returns>The text, on a Mac such as <c>Save Image (⌘S)</c>.</returns>
    internal static string Say(string text) => Say(text, IsMac);

    /// <inheritdoc cref="Say(string)"/>
    /// <param name="text">The text, such as <c>Save Image (Ctrl+S)</c>.</param>
    /// <param name="isMac">Whether it is a Mac.</param>
    internal static string Say(string text, bool isMac) => !isMac
        ? text
        : Shortcut().Replace(text, match => match.Groups["wheel"].Success
            ? $"Command+{match.Groups["wheel"].Value}"
            : $"{(match.Groups["shift"].Success ? "⇧" : "")}⌘{match.Groups["key"].Value}");

    /// <summary>
    ///  Gets a machine's key as it is named on this system's keyboard.
    /// </summary>
    /// <param name="keys">The keys, such as <c>Left Alt+Ctrl+F12</c>.</param>
    /// <param name="isMac">Whether it is a Mac.</param>
    /// <returns>The keys, on a Mac such as <c>Left Option+Control+F12</c>.</returns>
    internal static string NameKeys(string keys, bool isMac) => !isMac
        ? keys
        : keys.Replace("Ctrl", "Control", StringComparison.Ordinal).Replace("Alt", "Option", StringComparison.Ordinal);

    /// <summary>
    ///  Has Command+W close, and Command+M minimize, each window of the app. The image explorer and media library close
    ///  with Command+W themselves, as it closes their tabs first.
    /// </summary>
    internal static void Install()
    {
        if (!IsMac) { return; }
        InputElement.KeyDownEvent.AddClassHandler<Window>((window, e) =>
        {
            if (e.Handled || e.KeyModifiers != KeyModifiers.Meta) { return; }
            if (e.Key == Key.W && window is not MediaWindow) { window.Close(); }
            else if (e.Key == Key.M) { window.WindowState = WindowState.Minimized; }
            else { return; }
            e.Handled = true;
        });
    }

    // The function keys, Break, Pause and Space keep Ctrl: Command with them is the Mac's own, or nothing.
    [GeneratedRegex(@"Ctrl\+(?:(?<wheel>Mouse Wheel)|(?<shift>Shift\+)?(?<key>Enter|[A-Z0-9=+\-](?![A-Za-z0-9])))")]
    private static partial Regex Shortcut();
}
