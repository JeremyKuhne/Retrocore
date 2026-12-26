// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  How a release of a library starts, for <see cref="LibraryEditor.Start"/>. What is null stays as it is, or for a new
///  start is left to Retrocore to choose.
/// </summary>
/// <param name="Name">What to call it, such as <c>Level editor</c>; a release's start of that name is changed.</param>
/// <param name="Machine">The machine's catalog id, such as <c>c64</c>.</param>
/// <param name="Images">The images in its drives, in order, as <see cref="LibraryEditor.Find"/> finds them.</param>
/// <param name="Settings">The machine's settings.</param>
/// <param name="Startup">The startup script, as a machine file has it (<see cref="StartupScript"/>).</param>
/// <param name="From">
///  Where an agent or a program found this, which then waits to be reviewed; or null for a person's own.
/// </param>
internal sealed record StartOf(
    string? Name = null,
    string? Machine = null,
    IReadOnlyList<string>? Images = null,
    IReadOnlyDictionary<string, string>? Settings = null,
    JsonObject? Startup = null,
    string? From = null);
