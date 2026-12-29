// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What the details of a library's entries are called.
/// </summary>
internal static class DetailNames
{
    /// <summary>
    ///  Gets what a detail is called.
    /// </summary>
    /// <param name="key">Its key, such as <c>system</c>.</param>
    /// <param name="named">What the entry's name is called, such as <c>Release</c>, or null for <c>Name</c>.</param>
    /// <returns>The name, such as <c>Needs</c>.</returns>
    internal static string Of(string key, string? named = null) => key switch
    {
        "name" when named is not null => named,
        "system" => "Needs",
        "origin" => "From",
        "originalName" => "Original Name",
        "" => "",
        _ => char.ToUpperInvariant(key[0]) + key[1..]
    };

    /// <summary>
    ///  Gets what to type for a detail, where its name does not say.
    /// </summary>
    /// <param name="key">Its key.</param>
    /// <returns>An example, or null.</returns>
    internal static string? Example(string key) => key switch
    {
        "year" => "Such as 1983",
        "kind" => "Such as game or system",
        "tags" => "Words with commas between",
        "machines" => "Machine ids with commas between, such as apple2-iie",
        "platform" => "Such as Apple II",
        "system" => "What it needs to run, such as CP/M",
        "origin" => "Where it is from, such as a web address",
        "label" => "Such as Disk 1",
        "use" => "Such as startup or install",
        _ => null
    };
}
