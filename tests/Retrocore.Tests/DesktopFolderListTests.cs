// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  The list of folders in the Desktop's settings.
/// </summary>
[TestClass]
public sealed class DesktopFolderListTests
{
    /// <summary>
    ///  A folder dropped nearest a gap between rows, each 42 high, goes there, and one dropped by its own row stays.
    /// </summary>
    /// <param name="from">The row it is dragged from, of three.</param>
    /// <param name="y">Where it is dropped.</param>
    /// <param name="places">How far it moves.</param>
    [TestMethod]
    [DataRow(2, 8.0, -2)]
    [DataRow(2, 50.0, -1)]
    [DataRow(2, 100.0, 0)]
    [DataRow(0, 30.0, 0)]
    [DataRow(0, 90.0, 1)]
    [DataRow(0, 500.0, 2)]
    [DataRow(1, -30.0, -1)]
    public void AFolderIsDroppedInTheNearestGap(int from, double y, int places) =>
        FolderList.Places(from, y, count: 3).Should().Be(places);

    /// <summary>
    ///  A long path keeps its start, which is the server and share of one on the network.
    /// </summary>
    [TestMethod]
    [OSCondition(OperatingSystems.Windows)]
    public void ALongPathIsCutInTheMiddle()
    {
        Options.Shorten(@"C:\Users\someone\OneDrive\Documents\Emulation\Retrocore").Should().Be(@"C:\Users\...\Emulation\Retrocore");
        Options.Shorten(@"\\nas\share\computers\emulation\machines\retrocore").Should().Be(@"\\nas\share\...\machines\retrocore");
    }

    /// <summary>
    ///  A folder goes by the last part of its path, and a drive by all of it.
    /// </summary>
    [TestMethod]
    public void AFolderGoesByItsLastPart()
    {
        new FolderItem(Path.Join("roms", "atari") + Path.DirectorySeparatorChar).Name.Should().Be("atari");
        string root = Path.GetPathRoot(Path.GetTempPath()) ?? "/";
        new FolderItem(root).Name.Should().Be(root);
    }
}