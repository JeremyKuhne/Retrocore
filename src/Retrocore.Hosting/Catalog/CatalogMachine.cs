// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  A machine Retrocore can start.
/// </summary>
/// <param name="Id">A stable key, such as <c>apple2-iiplus</c>.</param>
/// <param name="Label">The machine's name.</param>
/// <param name="Detail">What it is.</param>
/// <param name="Configuration">The launch options that make it this machine.</param>
/// <param name="Choices">Its settings.</param>
internal sealed record CatalogMachine(
    string Id,
    string Label,
    string Detail,
    IReadOnlyDictionary<string, string> Configuration,
    IReadOnlyList<MachineChoice> Choices)
{
    /// <summary>
    ///  Gets whether the machine is an Atari XL or XE whose BASIC is built in rather than a cartridge: all but the 1200XL.
    /// </summary>
    internal bool HasBuiltInAtariBasic => HasBuiltInBasic(Id);

    /// <summary>
    ///  Gets whether a launch's <c>model</c> is an Atari XL or XE with BASIC built in.
    /// </summary>
    /// <param name="model">The model, if the launch names one.</param>
    /// <returns><see langword="true"/> for one of the four.</returns>
    internal static bool HasBuiltInBasic(string? model) =>
        model is "atari600xl" or "atari800xl" or "atari65xe" or "atari130xe";
}