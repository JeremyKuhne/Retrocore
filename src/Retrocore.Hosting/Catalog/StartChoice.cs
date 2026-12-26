// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  A thing a machine can start with, as Start Machine's second quick pick lists it.
/// </summary>
/// <param name="Kind">What it is.</param>
/// <param name="Label">What the pick calls it.</param>
/// <param name="Detail">Where it goes.</param>
/// <param name="Formats">
///  The file extensions the file chooser offers, without the dot; none for the bare machine.
/// </param>
internal sealed record StartChoice(StartKind Kind, string Label, string Detail, IReadOnlyList<string> Formats);
