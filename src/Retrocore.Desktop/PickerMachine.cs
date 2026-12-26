// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A row of the <see cref="MachinePicker"/>: a machine, which may come in several versions the catalog lists apart.
/// </summary>
/// <param name="Group">The group the picker lists it in: its maker's, or its family's.</param>
/// <param name="Makers">Its makers, brands and nicknames that the group does not name, for the search.</param>
/// <param name="Label">Its name, without the version.</param>
/// <param name="Summary">Its processor and memory, and little else.</param>
/// <param name="Names">Other names a search finds it by, one to a line, as <c>c64</c>.</param>
/// <param name="Variants">Its versions, the usual one first; most machines have one.</param>
internal sealed record PickerMachine(
    string Group,
    string Makers,
    string Label,
    string Summary,
    string Names,
    IReadOnlyList<PickerVariant> Variants);