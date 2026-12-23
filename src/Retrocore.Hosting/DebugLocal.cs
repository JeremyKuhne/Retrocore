// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A local variable of a call in progress, as <see cref="IDebugModule.Locals"/> finds it.
/// </summary>
/// <param name="Name">The variable's name.</param>
/// <param name="Address">Where it is in memory.</param>
/// <param name="Value">Its value, a word.</param>
internal readonly record struct DebugLocal(string Name, uint Address, ushort Value);
