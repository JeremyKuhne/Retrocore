// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Something wrong with a file that <see cref="VolumeCopy"/> was to copy.
/// </summary>
/// <param name="Path">The file's path in its volume.</param>
/// <param name="Problem">What is wrong.</param>
/// <param name="Copied">Whether the file was copied all the same.</param>
/// <param name="Taken">Whether a file kept it from being copied, one <see cref="NameTaken.Replace"/> replaces.</param>
public sealed record VolumeCopyProblem(string Path, string Problem, bool Copied, bool Taken = false);
