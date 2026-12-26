// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What <see cref="LibraryEditor.Add"/> added.
/// </summary>
/// <param name="Title">The title.</param>
/// <param name="Release">Its release.</param>
/// <param name="Images">The images the release has now that it did not have.</param>
/// <param name="Already">The paths of those it had already.</param>
internal sealed record AddedImages(JsonObject Title, JsonObject Release, IReadOnlyList<JsonObject> Images, IReadOnlyList<string> Already);
