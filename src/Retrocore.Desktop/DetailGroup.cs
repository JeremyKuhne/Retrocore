// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Details that a box asks for together.
/// </summary>
/// <param name="Name">What a change of them is of, such as <c>This release</c>, or null to not say.</param>
/// <param name="Fields">The details.</param>
internal sealed record DetailGroup(string? Name, IReadOnlyList<DetailField> Fields);
