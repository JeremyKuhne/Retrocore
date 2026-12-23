// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A setting that adds something to a machine, such as the TI-99/4A's Speech Synthesizer, rather than choosing one of
///  its own parts.
/// </summary>
/// <param name="Machine">The machine option of the machines that have the setting, such as <c>ti99-4a</c>.</param>
/// <param name="Option">The setting's launch option.</param>
/// <param name="Connector">What it plugs into, as a heading in the list of what can be added.</param>
/// <param name="Name">What it is called, or null to call it as the setting's value is.</param>
/// <param name="Rows">The hardware rows that show the same thing.</param>
internal sealed record ExpansionOption(string Machine, string Option, string Connector, string? Name, params string[] Rows);