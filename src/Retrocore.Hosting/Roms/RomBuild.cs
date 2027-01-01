// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A ROM that an SDK folder's sources built.
/// </summary>
/// <param name="Bytes">The chip's bytes.</param>
/// <param name="Sources">The assemblies they came from, which the debugger shows their source by.</param>
internal sealed record RomBuild(byte[] Bytes, IReadOnlyList<AssemblyResult> Sources);
