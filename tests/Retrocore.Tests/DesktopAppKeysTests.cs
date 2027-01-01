// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  The app's own shortcuts on a Mac, where Command does what Ctrl does elsewhere.
/// </summary>
[TestClass]
public sealed class DesktopAppKeysTests
{
    /// <summary>
    ///  Command counts as Ctrl on a Mac only, and Ctrl still works there.
    /// </summary>
    [TestMethod]
    public void CommandIsCtrlOnAMac()
    {
        AppKeys.Of(KeyModifiers.Meta | KeyModifiers.Shift, isMac: true).Should().Be(KeyModifiers.Control | KeyModifiers.Shift);
        AppKeys.Of(KeyModifiers.Control, isMac: true).Should().Be(KeyModifiers.Control);
        AppKeys.Of(KeyModifiers.Alt, isMac: true).Should().Be(KeyModifiers.Alt);
        AppKeys.Of(KeyModifiers.Meta, isMac: false).Should().Be(KeyModifiers.Meta);
        AppKeys.Of(KeyModifiers.Meta | KeyModifiers.Control, isMac: true).Should().Be(KeyModifiers.Meta | KeyModifiers.Control);
    }

    /// <summary>
    ///  Tooltips and hints name Command on a Mac, but for keys that stay Ctrl's.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="onMac">The text on a Mac.</param>
    [TestMethod]
    [DataRow("Save Image (Ctrl+S)", "Save Image (⌘S)")]
    [DataRow("Go To… (Ctrl+Shift+P)", "Go To… (⇧⌘P)")]
    [DataRow("Start the release selected (Ctrl+Enter)", "Start the release selected (⌘Enter)")]
    [DataRow("Ctrl+Mouse Wheel also zooms.", "Command+Mouse Wheel also zooms.")]
    [DataRow("Show or hide the sectors (Ctrl+F3)", "Show or hide the sectors (Ctrl+F3)")]
    [DataRow("Ctrl+Space Always Suggests", "Ctrl+Space Always Suggests")]
    [DataRow("press Ctrl+F12", "press Ctrl+F12")]
    public void TextNamesCommandOnAMac(string text, string onMac)
    {
        AppKeys.Say(text, isMac: true).Should().Be(onMac);
        AppKeys.Say(text, isMac: false).Should().Be(text);
    }

    /// <summary>
    ///  Menus show Command on a Mac, and a machine's keys have the names on a Mac's keyboard.
    /// </summary>
    [TestMethod]
    public void MenusAndMachineKeysHaveAMacsNames()
    {
        KeyGesture keys = new(Key.Z, KeyModifiers.Control | KeyModifiers.Shift);
        AppKeys.Shown(keys, isMac: true).Should().Be(new KeyGesture(Key.Z, KeyModifiers.Meta | KeyModifiers.Shift));
        AppKeys.Shown(keys, isMac: false).Should().BeSameAs(keys);
        KeyGesture own = new(Key.F, KeyModifiers.Meta | KeyModifiers.Control);
        AppKeys.Shown(own, isMac: true).Should().BeSameAs(own);
        AppKeys.Shown(keys: null, isMac: true).Should().BeNull();
        AppKeys.NameKeys("Left Alt+Ctrl+F12", isMac: true).Should().Be("Left Option+Control+F12");
        AppKeys.NameKeys("Left Alt+Ctrl+F12", isMac: false).Should().Be("Left Alt+Ctrl+F12");
    }
}
