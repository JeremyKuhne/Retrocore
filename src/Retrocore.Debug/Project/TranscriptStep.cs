// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug.Project;

/// <summary>
///  A step of a <see cref="ProjectTranscript"/>: a line to type or text to see.
/// </summary>
/// <param name="Line">Its line in the file, from 1.</param>
/// <param name="Input">The line typed, without its Return, or null.</param>
/// <param name="Expect">The text a screen row must show, or null.</param>
internal sealed record TranscriptStep(int Line, string? Input, string? Expect);
