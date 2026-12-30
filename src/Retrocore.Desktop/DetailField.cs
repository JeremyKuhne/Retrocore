// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A detail as a box asks for it.
/// </summary>
/// <param name="Name">What it is called there.</param>
/// <param name="Detail">The detail.</param>
/// <param name="MustStay">Whether it can't be taken out, as a title's name can't.</param>
internal sealed record DetailField(string Name, LibraryDetail Detail, bool MustStay = false);
