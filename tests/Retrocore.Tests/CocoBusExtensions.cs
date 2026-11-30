// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;

namespace Retrocore.Tests;

/// <summary>
///  The CoCo video a test knows its model has.
/// </summary>
internal static class CocoBusExtensions
{
    /// <summary>
    ///  Gets a CoCo 1's or 2's video, failing the test on a CoCo 3.
    /// </summary>
    /// <param name="bus">The bus.</param>
    /// <returns>The 6847 VDG's video.</returns>
    public static CocoVideo RequireVideo(this CocoBus bus) =>
        bus.Video ?? throw new AssertFailedException("A CoCo 3 has no 6847 video.");

    /// <summary>
    ///  Gets a CoCo 3's video, failing the test on a CoCo 1 or 2.
    /// </summary>
    /// <param name="bus">The bus.</param>
    /// <returns>The GIME's video.</returns>
    public static Coco3Video RequireCoco3Video(this CocoBus bus) =>
        bus.Coco3Video ?? throw new AssertFailedException("Only a CoCo 3 has the GIME's video.");
}
