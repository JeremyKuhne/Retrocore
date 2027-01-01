// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  The ROMs that go together in a piece of hardware.
/// </summary>
/// <param name="Id">Its id, such as <c>apple2-iie-enhanced</c>.</param>
/// <param name="Name">Its name, such as <c>Enhanced IIe</c>.</param>
/// <param name="Description">What it is, or null.</param>
/// <param name="Hardware">The ids of the hardware it is made for.</param>
/// <param name="BasedOn">The id of the set whose ROMs it has where it names none, or null.</param>
/// <param name="Roms">The ROM in each socket it names, by the socket's id.</param>
/// <param name="IsOwn">Whether it is one the person made.</param>
internal sealed record RomSet(
    string Id,
    string Name,
    string? Description,
    IReadOnlyList<string> Hardware,
    string? BasedOn,
    IReadOnlyDictionary<string, RomChoice> Roms,
    bool IsOwn = false)
{
    /// <summary>
    ///  Gets whether it has a ROM that is still being worked on, so it isn't ready to share.
    /// </summary>
    internal bool IsLive => Roms.Values.Any(rom => rom.IsLive);
}
