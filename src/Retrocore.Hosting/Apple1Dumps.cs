// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The chips an Apple-1 launch's ROMs give, each null where the SDK's build stands in for it.
/// </summary>
/// <param name="Monitor">The Monitor's PROMs, <c>wozmon.bin</c> or the SDK's build.</param>
/// <param name="Cassette">The cassette interface's PROM, <c>aci.bin</c>, or null for the SDK's build.</param>
/// <param name="Basic">Apple-1 BASIC, <c>basic.bin</c>, or null for the SDK's build.</param>
internal sealed record Apple1Dumps(byte[] Monitor, byte[]? Cassette, byte[]? Basic);
