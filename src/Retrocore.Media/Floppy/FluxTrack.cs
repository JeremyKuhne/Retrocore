// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  What decoding a flux image found on one track.
/// </summary>
/// <param name="Cylinder">The physical cylinder.</param>
/// <param name="Side">The side.</param>
/// <param name="Sectors">The sectors the disk has on the track.</param>
/// <param name="CrcErrors">The sectors whose data no revolution read with a good CRC.</param>
/// <param name="IdCrcErrors">The ID fields no revolution read with a good CRC, which the disk leaves out.</param>
/// <param name="MissingData">The ID fields no data field followed in any revolution, which the disk leaves out.</param>
public sealed record FluxTrack(int Cylinder, int Side, int Sectors, int CrcErrors, int IdCrcErrors, int MissingData);