// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A dump of a ROM whose bytes are in another order than the chip's own, as one read in another chip's socket is, or that
///  has another chip's bytes too.
/// </summary>
/// <param name="Key">The dump's key.</param>
/// <param name="Order">The order its bytes are in (<see cref="RomOrders"/>).</param>
internal sealed record RomReading(RomKey Key, string Order);
