// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The MacWorks images beside the TOSEC Lisa ones, in the plans repository's <c>assets/lisa-disks/macworks</c>.
/// </summary>
internal static class MacWorksDisks
{
    /// <summary>
    ///  Gets the images' folder, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The folder.</returns>
    public static string Directory()
    {
        string directory = Path.GetFullPath(Path.Join(LisaDiskController.DiskDirectory(), "..", "macworks"));
        if (!System.IO.Directory.Exists(directory))
        {
            Assert.Inconclusive("Put the MacWorks images in a macworks folder beside RETROCORE_LISA_DISKS.");
        }

        return directory;
    }
}
