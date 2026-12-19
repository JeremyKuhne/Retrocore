// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Debug;

/// <summary>
///  Gets the CPU an assembly uses at a line of a file.
/// </summary>
/// <param name="path">The file's full path.</param>
/// <param name="line">The zero-based line.</param>
/// <param name="ambiguous">Whether the places that include the file use different CPUs.</param>
/// <returns>The CPU, or null when it is not known.</returns>
internal delegate InstructionSet? CpuAt(string path, int line, out bool ambiguous);
