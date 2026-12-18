// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug.Project;

/// <summary>
///  A target a project file gives that cannot be built as written.
/// </summary>
/// <param name="Name">The target's name, as the file gives it.</param>
/// <param name="Problem">What is wrong with it: the message, naming the file and the target.</param>
internal sealed record InvalidTarget(string Name, string Problem);
