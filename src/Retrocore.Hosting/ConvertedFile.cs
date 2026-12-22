// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A file's text or BASIC program in the form another system keeps it, as <see cref="TextConversion"/> makes it.
/// </summary>
/// <param name="Name">The name to give the file, or the nearest that the volume takes.</param>
/// <param name="Contents">The contents.</param>
/// <param name="Type">The type to give the file, or null where its name alone says it.</param>
/// <param name="Address">The address or auxiliary type to give the file, or null.</param>
/// <param name="Problem">What did not convert as it might be expected to, or null.</param>
public sealed record ConvertedFile(string Name, byte[] Contents, string? Type = null, int? Address = null, string? Problem = null);
