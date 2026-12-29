// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  An image of a release, in the editor of how the release starts.
/// </summary>
/// <param name="Id">Its id in the library.</param>
/// <param name="Name">What to call it, such as <c>Side A</c>.</param>
/// <param name="Machines">The machines that take it.</param>
/// <param name="Likely">The machine Retrocore chooses for it, or null when it cannot tell.</param>
internal sealed record StartupImage(string Id, string Name, IReadOnlyList<CatalogMachine> Machines, CatalogMachine? Likely);
