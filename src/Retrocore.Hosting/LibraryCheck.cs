// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  How a library is (<see cref="LibraryEditor.Check"/>).
/// </summary>
/// <param name="Problems">What is wrong, each a sentence; none when all is well.</param>
/// <param name="ToReview">How many details an agent or a program filled in that nobody has accepted.</param>
/// <param name="Untitled">How many images are in no title.</param>
internal sealed record LibraryCheck(IReadOnlyList<string> Problems, int ToReview, int Untitled);
