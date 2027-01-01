// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  One of the 16 firm-sectored starting positions on a Helios II track (<em>Helios II Disk Memory System Manual</em>,
///  730009, 2nd printing, Mar 1978, §7.4.1–§7.4.2, pp. 7-6..8).
/// </summary>
internal sealed class HeliosSectorSlot
{
    /// <summary>
    ///  Gets or sets whether a header sync mark and 13-byte header with 2-byte CRC are recorded at this sector mark.
    /// </summary>
    internal bool HasHeader { get; set; }

    /// <summary>
    ///  Gets the 13-byte header identifier field.
    /// </summary>
    internal byte[] Header { get; } = new byte[HeliosDisk.HeaderBytes];

    /// <summary>
    ///  Gets or sets the 16-bit big-endian CRC recorded after <see cref="Header"/>.
    /// </summary>
    internal ushort HeaderCrc { get; set; }

    /// <summary>
    ///  Gets or sets whether a data sync mark, variable-length data payload, and 2-byte CRC follow the header.
    /// </summary>
    internal bool HasData { get; set; }

    /// <summary>
    ///  Gets or sets the recorded data bytes (<c>0</c> to <see cref="HeliosDisk.MaximumDataBytes"/> bytes).
    /// </summary>
    internal byte[] Data { get; set; } = [];

    /// <summary>
    ///  Gets or sets the 16-bit big-endian CRC recorded after <see cref="Data"/>.
    /// </summary>
    internal ushort DataCrc { get; set; }

    /// <summary>
    ///  Gets whether <see cref="Header"/> and <see cref="HeaderCrc"/> pass the hardware CRC-16 check.
    /// </summary>
    internal bool IsHeaderCrcValid => HasHeader && HeliosDisk.VerifyCrc(Header, HeaderCrc);

    /// <summary>
    ///  Gets whether <see cref="Data"/> and <see cref="DataCrc"/> pass the hardware CRC-16 check.
    /// </summary>
    internal bool IsDataCrcValid => HasData && HeliosDisk.VerifyCrc(Data, DataCrc);

    /// <summary>
    ///  Clears both header and data from this slot, as when spanned over by an earlier multi-sector block.
    /// </summary>
    internal void Clear()
    {
        HasHeader = false;
        Array.Clear(Header);
        HeaderCrc = 0;
        HasData = false;
        Data = [];
        DataCrc = 0;
    }

    /// <summary>
    ///  Creates a deep copy of this sector slot.
    /// </summary>
    /// <returns>The cloned slot.</returns>
    internal HeliosSectorSlot Clone()
    {
        HeliosSectorSlot copy = new()
        {
            HasHeader = HasHeader,
            HeaderCrc = HeaderCrc,
            HasData = HasData,
            Data = [.. Data],
            DataCrc = DataCrc,
        };

        Header.CopyTo(copy.Header, 0);
        return copy;
    }
}
