// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  A machine the app showed before another was put in its place, by a <c>--machine</c> start or by a machine set aside
///  put back, kept with its recovery id so the disks and tapes its recovery journal keeps are offered until the person
///  decides for them.
/// </summary>
/// <param name="RecoveryId">Its recovery id, which names its journal in local data.</param>
/// <param name="Machine">Its launch configuration.</param>
/// <param name="MachineState">Its cards and media, as a saved machine keeps them, or null.</param>
internal sealed record SetAsideMachine(string RecoveryId, JsonObject Machine, JsonObject? MachineState);
