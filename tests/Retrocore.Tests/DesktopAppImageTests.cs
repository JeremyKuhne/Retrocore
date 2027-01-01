// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  Tests how the app finds the AppImage it runs from.
/// </summary>
[TestClass]
public sealed class DesktopAppImageTests
{
    /// <summary>
    ///  The app is in an AppImage only when its own folder is, as what an AppImage starts has the same environment.
    /// </summary>
    /// <param name="file">The file the environment names.</param>
    /// <param name="contents">The folder of its contents.</param>
    /// <param name="found">The AppImage found.</param>
    [TestMethod]
    [DataRow("/apps/Retrocore.AppImage", "/mount/one", "/apps/Retrocore.AppImage")]
    [DataRow("/apps/Retrocore.AppImage", "/mount/one/", "/apps/Retrocore.AppImage")]
    [DataRow("/apps/Other.AppImage", "/mount/on", null)]
    [DataRow("/apps/Other.AppImage", null, null)]
    [DataRow(null, "/mount/one", null)]
    public void TheAppImageIsTheProgramsOwn(string? file, string? contents, string? found) =>
        AppImage.Find(file, contents?.Replace('/', Path.DirectorySeparatorChar), Path.Join("/mount", "one", "usr", "bin").Replace('/', Path.DirectorySeparatorChar))
            .Should().Be(found);
}
