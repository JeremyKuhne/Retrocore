// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a key, or keys held together, of the person's keyboard does.
/// </summary>
/// <param name="Keys">The keys, such as <c>Ctrl+F12</c>.</param>
/// <param name="Does">What they do, such as the machine's key they press.</param>
internal readonly record struct KeyShortcut(string Keys, string Does);