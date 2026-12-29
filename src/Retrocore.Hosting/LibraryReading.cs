// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  How far reading a library's new and changed files is (<see cref="LibraryIndex.Reading"/>).
/// </summary>
/// <param name="Library">The library's name.</param>
/// <param name="Done">How many of its files are done.</param>
/// <param name="Of">How many files it has.</param>
internal sealed record LibraryReading(string Library, int Done, int Of);
