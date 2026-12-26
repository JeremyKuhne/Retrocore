// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Avalonia.Input;
using Retrocore.Desktop;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The keys the Desktop's keys panel lists.
/// </summary>
[TestClass]
public sealed class DesktopKeyShortcutsTests
{
    /// <summary>
    ///  Every machine of the catalog has its keys listed, each once, with the one that resets it.
    /// </summary>
    [TestMethod]
    public void EveryCatalogMachineHasItsKeys()
    {
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            string kind = MachineCatalog.Kind(MachineCatalog.Configuration(machine)["machine"]?.GetValue<string>() ?? "apple2");
            IReadOnlyList<KeyShortcut> keys = KeyShortcuts.For(kind, machine.Label);
            keys.Select(key => key.Keys).Should().OnlyHaveUniqueItems(machine.Id).And.Contain("Ctrl+F12", machine.Id);
        }
    }

    /// <summary>
    ///  Ctrl types the Apple II's control characters that aren't letters, and AltGr, which is Ctrl with Alt, doesn't.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="shift">Whether Shift is held too.</param>
    /// <param name="code">The control character.</param>
    [TestMethod]
    [DataRow(Key.D2, true, 0)]
    [DataRow(Key.OemOpenBrackets, false, 27)]
    [DataRow(Key.OemPipe, false, 28)]
    [DataRow(Key.OemCloseBrackets, false, 29)]
    [DataRow(Key.D6, true, 30)]
    [DataRow(Key.OemMinus, true, 31)]
    public void ControlTypesTheAppleIIsOtherControlCharacters(Key key, bool shift, int code)
    {
        KeyModifiers held = KeyModifiers.Control | (shift ? KeyModifiers.Shift : KeyModifiers.None);
        KeyMap.Code("apple2", key, held).Should().Be(code);
        KeyMap.Code("apple3", key, held).Should().Be(code);
        KeyMap.Code("apple2", key, held | KeyModifiers.Alt).Should().BeNull();
        KeyMap.Code("apple2", key, held & ~KeyModifiers.Control).Should().BeNull();
    }

    /// <summary>
    ///  The MSX's keys that a PC has no name for, whose codes are its keyboard's.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="shift">Whether Shift is held too.</param>
    /// <param name="code">The code it types.</param>
    /// <param name="model">The model, of which only the FS-A1ST has a PAUSE key.</param>
    [TestMethod]
    [DataRow(Key.F11, false, MsxTyping.CapsKey)]
    [DataRow(Key.F12, false, MsxTyping.KanaKey)]
    [DataRow(Key.F12, true, MsxTyping.RomanKanaKey)]
    [DataRow(Key.PageDown, false, MsxTyping.ExecuteKey)]
    [DataRow(Key.PageUp, false, MsxTyping.CancelKey)]
    [DataRow(Key.Pause, false, MsxTyping.StopKey)]
    [DataRow(Key.Pause, true, MsxTyping.StopKey)]
    [DataRow(Key.Pause, true, MsxTyping.PauseKey, "FS-A1ST")]
    public void MsxKeysTypeTheirCodes(Key key, bool shift, int code, string? model = "FS-A1WX") =>
        KeyMap.Code("msx", key, shift ? KeyModifiers.Shift : KeyModifiers.None, model).Should().Be(code);

    /// <summary>
    ///  A machine is called by its name, in the window's title and the keys panel's, when its hardware's row is only
    ///  Model.
    /// </summary>
    /// <param name="id">The catalog machine.</param>
    /// <param name="name">Its name.</param>
    [TestMethod]
    [DataRow("pet4032", "Commodore PET 4032")]
    [DataRow("ti99-4a", "TI-99/4A")]
    [DataRow("apple2-iie", "Apple IIe")]
    public void MachinesAreCalledByTheirNames(string id, string name)
    {
        CatalogMachine machine = MachineCatalog.ById(id) ?? throw new AssertFailedException($"No {id}.");
        using MachineHost host = new(MachineCatalog.Configuration(machine));
        host.Name.Should().Be(name);
    }

    /// <summary>
    ///  The machines whose models' keyboards differ list the model's own keys.
    /// </summary>
    /// <param name="machine">The key map.</param>
    /// <param name="model">The model.</param>
    /// <param name="keys">The person's keys.</param>
    /// <param name="does">What they do, or null when the model has no such key.</param>
    [TestMethod]
    [DataRow("apple2", "Apple II Plus", "Left Alt", "Button 0")]
    [DataRow("apple2", "Apple IIe (enhanced)", "Left Alt", "Open Apple")]
    [DataRow("apple2", "Apple IIe (enhanced)", "Right Alt", "Closed Apple")]
    [DataRow("apple3", null, "Right Alt", "Solid Apple")]
    [DataRow("atari800", "Atari 800", "F1", null)]
    [DataRow("atari800", "Atari 800XL", "F1", "Help")]
    [DataRow("atari800", "Atari 800XL", "F5 to F8", null)]
    [DataRow("atari800", "Atari 1200XL", "F5 to F8", "F1 to F4")]
    [DataRow("ti99-4a", "TI-99/4A", "Ctrl+Letter", "CTRL")]
    [DataRow("ti99-4a", "TI-99/4", "Ctrl+Letter", null)]
    [DataRow("ti99-4a", "TI-99/4", "F9", "BACK")]
    [DataRow("msx", "NMS 8250", "F12", null)]
    [DataRow("msx", "FS-A1WX", "F12", "Kana, by the keys they are on")]
    [DataRow("msx", "FS-A1WX", "Shift+Pause", null)]
    [DataRow("msx", "CX5M", "F12", "Play the music keyboard with the keys, and again to type")]
    [DataRow("msx", "FS-A1ST", "F12", "Kana, by the keys they are on")]
    [DataRow("msx", "FS-A1ST", "Shift+Pause", "PAUSE, and again to go on")]
    public void ModelsListTheirOwnKeys(string machine, string? model, string keys, string? does) =>
        KeyShortcuts.For(machine, model).Where(key => key.Keys == keys).Select(key => key.Does).SingleOrDefault().Should().Be(does);
}