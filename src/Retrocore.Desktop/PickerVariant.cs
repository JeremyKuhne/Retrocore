// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  One version of a <see cref="PickerMachine"/>: the catalog's machine it starts.
/// </summary>
/// <param name="Label">What the version is called beside the others of its row, as <c>Level I</c>.</param>
/// <param name="Machine">The catalog's machine.</param>
/// <param name="Names">Other names a search finds this version by, one to a line.</param>
internal sealed record PickerVariant(string Label, CatalogMachine Machine, string Names = "");