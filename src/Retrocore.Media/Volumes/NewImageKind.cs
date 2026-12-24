// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A kind of disk or tape that <see cref="NewImage"/> makes.
/// </summary>
/// <param name="Id">What the command line calls it, such as <c>dos33</c>.</param>
/// <param name="System">The system whose disk it is, such as <c>DOS 3.3</c>.</param>
/// <param name="Extensions">The extensions of the images it is made in, the usual first, each with its dot.</param>
/// <param name="LongestName">The most characters a volume's name has, or 0 when it has none.</param>
/// <param name="Boots">Whether it can be made to start its machine, with the system from another disk.</param>
/// <param name="Kilobytes">
///  The least and most it can hold, in K, and what it holds when that isn't said, when it has a choice of sizes, or null.
/// </param>
public sealed record NewImageKind(
    string Id,
    string System,
    IReadOnlyList<string> Extensions,
    int LongestName = 0,
    bool Boots = true,
    (int Least, int Most, int Usual)? Kilobytes = null)
{
    /// <summary>
    ///  Gets whether it is a kind of tape, whose <see cref="System"/> says that.
    /// </summary>
    public bool IsTape { get; init; }

    /// <summary>
    ///  Gets what one is called after <c>a new</c>, such as <c>DOS 3.3 disk</c>.
    /// </summary>
    public string Title => IsTape ? System : $"{System} disk";
}
