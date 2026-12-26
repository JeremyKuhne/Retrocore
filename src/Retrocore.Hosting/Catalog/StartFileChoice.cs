// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  A machine that can start with a file, and what the file is to it.
/// </summary>
/// <param name="Machine">The machine.</param>
/// <param name="Kind">The kind of file, such as a disk or a tape.</param>
internal sealed record StartFileChoice(CatalogMachine Machine, StartKind Kind);
