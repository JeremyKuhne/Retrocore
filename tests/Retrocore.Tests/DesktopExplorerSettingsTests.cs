// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  How the image explorer was left is how it opens.
/// </summary>
[TestClass]
public sealed class DesktopExplorerSettingsTests
{
    /// <summary>
    ///  Its panes are closed at first, with a sector's bytes beside the map as ASCII, and each choice is kept.
    /// </summary>
    [TestMethod]
    public void ThePanesAreKept()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.json");
        try
        {
            DesktopSettings settings = DesktopSettings.Load(path);
            Panes(settings).Should().Equal(false, false, false, true, false, false);
            settings.ExplorerPreview = settings.ExplorerMap = settings.ExplorerInfo = true;
            settings.ExplorerBytes = false;
            settings.ExplorerBytesBelow = settings.ExplorerMachineCharacters = true;
            settings.Save().Should().BeTrue();
            Panes(DesktopSettings.Load(path)).Should().Equal(true, true, true, false, true, true);

            File.WriteAllText(path, """{ "desktop": { "explorerMap": "yes", "explorerBytes": 3, "explorerInfo": true } }""");
            Panes(DesktopSettings.Load(path)).Should().Equal(false, false, true, true, false, false);
        }
        finally
        {
            File.Delete(path);
            File.Delete(path + ".lock");
        }
    }

    /// <summary>
    ///  Images are compared side by side at first, with what is the same hidden and spaces counted, and each choice is
    ///  kept.
    /// </summary>
    [TestMethod]
    public void TheComparisonIsKept()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.json");
        try
        {
            DesktopSettings settings = DesktopSettings.Load(path);
            Comparison(settings).Should().Equal(true, true, true);
            settings.CompareLayout.Should().Be(DiffLayout.Both);
            settings.CompareLayout = DiffLayout.Left;
            settings.CompareHidesSame = settings.CompareSpaces = settings.CompareMoves = false;
            settings.Save().Should().BeTrue();
            settings = DesktopSettings.Load(path);
            settings.CompareLayout.Should().Be(DiffLayout.Left);
            Comparison(settings).Should().Equal(false, false, false);
        }
        finally
        {
            File.Delete(path);
            File.Delete(path + ".lock");
        }
    }

    /// <summary>
    ///  The BASIC editor suggests as somebody types until that is turned off, which is kept.
    /// </summary>
    [TestMethod]
    public void BasicSuggestionsAreKept()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.json");
        try
        {
            DesktopSettings settings = DesktopSettings.Load(path);
            settings.BasicSuggestions.Should().BeTrue();
            settings.BasicSuggestions = false;
            settings.Save().Should().BeTrue();
            DesktopSettings.Load(path).BasicSuggestions.Should().BeFalse();
        }
        finally
        {
            File.Delete(path);
            File.Delete(path + ".lock");
        }
    }

    private static bool[] Comparison(DesktopSettings settings) =>
        [settings.CompareHidesSame, settings.CompareSpaces, settings.CompareMoves];

    private static bool[] Panes(DesktopSettings settings) =>
    [
        settings.ExplorerPreview,
        settings.ExplorerMap,
        settings.ExplorerInfo,
        settings.ExplorerBytes,
        settings.ExplorerBytesBelow,
        settings.ExplorerMachineCharacters
    ];
}
