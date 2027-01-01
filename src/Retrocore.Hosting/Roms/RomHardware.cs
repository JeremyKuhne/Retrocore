// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A machine, card or drive that has ROM chips.
/// </summary>
/// <param name="Id">Its id, such as <c>apple2-iie-enhanced</c>.</param>
/// <param name="Name">Its name, such as <c>Apple IIe</c>.</param>
/// <param name="Board">
///  The id a ROM's <c>fits</c> names its sockets by: its own, or that of the hardware whose board it shares.
/// </param>
/// <param name="DefaultSet">The id of the set it has when none is chosen.</param>
/// <param name="Sockets">Its sockets, in the order they are listed.</param>
internal sealed record RomHardware(string Id, string Name, string Board, string DefaultSet, IReadOnlyList<RomSocket> Sockets);
