// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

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
    public void ModelsListTheirOwnKeys(string machine, string? model, string keys, string? does) =>
        KeyShortcuts.For(machine, model).Where(key => key.Keys == keys).Select(key => key.Does).SingleOrDefault().Should().Be(does);
}