// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

/// <summary>
///  Where some of a source line's code is in its file's code.
/// </summary>
/// <param name="Word">The first word, 0 being the first of the file's code. The code goes on to the next place.</param>
/// <param name="Line">The line, or null when it is in a file that isn't on the host.</param>
/// <param name="Begins">
///  Whether the line begins here, so a breakpoint on it stops here, and not at a loop's test at its end.
/// </param>
internal readonly record struct BcplPlace(int Word, SourceLine? Line, bool Begins);
