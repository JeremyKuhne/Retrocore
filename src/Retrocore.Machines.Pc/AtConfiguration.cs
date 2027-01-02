// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  What IBM's Setup program writes in the battery's memory: what the machine has, for its BIOS.
/// </summary>
internal static class AtConfiguration
{
    // The clock's registers A and B: its 32.768 kHz crystal with a periodic rate of 976 µs, and 24 hours in BCD.
    private const byte TimeBase = 0x26;
    private const byte TwentyFourHours = 0x02;

    /// <summary>
    ///  Writes the configuration and its checksum.
    /// </summary>
    /// <param name="clock">The clock.</param>
    /// <param name="options">What the machine has.</param>
    internal static void Write(Mc146818 clock, AtOptions options)
    {
        clock.Write(0x0A, TimeBase);
        clock.Write(0x0B, TwentyFourHours);

        int first = DriveType(options.Drives, 0);
        int second = DriveType(options.Drives, 1);
        clock.Write(0x10, (byte)((first << 4) | second));
        clock.Write(0x14, Equipment(options));
        clock.Write(0x15, (byte)options.RamKilobytes);
        clock.Write(0x16, (byte)(options.RamKilobytes >> 8));
        clock.Write(0x17, (byte)options.ExtendedKilobytes);
        clock.Write(0x18, (byte)(options.ExtendedKilobytes >> 8));

        WriteChecksum(clock);
        clock.Write(0x30, (byte)options.ExtendedKilobytes);
        clock.Write(0x31, (byte)(options.ExtendedKilobytes >> 8));
        int year = (options.StartTime ?? DateTime.Now).Year;
        clock.Write(0x32, (byte)((year / 1000 << 4) | (year / 100 % 10)));
        clock.Write(0x33, (byte)(options.RamKilobytes == 640 ? 0x80 : 0));
    }

    /// <summary>
    ///  Writes the fixed disk drives' types.
    /// </summary>
    /// <param name="clock">The clock.</param>
    /// <param name="drives">The two drives.</param>
    /// <remarks>
    ///  <para>
    ///   A drive with its image's own shape is of type 15, which says that the byte <c>19h</c>, or <c>1Ah</c> for the
    ///   second drive, has a greater one, and there of <see cref="AtFixedDisk.OwnType"/>. Its shape is from <c>1Bh</c>, or
    ///   from <c>24h</c> for the second: the cylinders, the heads, the cylinder that writes are compensated from, the
    ///   control byte, where the heads are parked, and the sectors. The places are a choice, for Retrocore's BIOS alone.
    ///  </para>
    /// </remarks>
    internal static void WriteFixedDisks(Mc146818 clock, IReadOnlyList<AtFixedDisk> drives)
    {
        const int Extended = 15;
        const int ShapeBytes = 9;
        int types = 0;
        for (int index = 0; index < 2; index++)
        {
            AtFixedDisk drive = drives[index];
            types = (types << 4) | Math.Min(drive.Type, Extended);
            if (!drive.HasOwnShape) { continue; }
            clock.Write(0x19 + index, (byte)drive.Type);
            ReadOnlySpan<byte> shape =
            [
                (byte)drive.Cylinders, (byte)(drive.Cylinders >> 8),
                (byte)drive.Heads,
                0xFF, 0xFF,
                (byte)(drive.Heads > 8 ? 0x08 : 0),
                (byte)drive.Cylinders, (byte)(drive.Cylinders >> 8),
                (byte)drive.Sectors
            ];

            for (int place = 0; place < ShapeBytes; place++)
            {
                clock.Write(0x1B + (index * ShapeBytes) + place, drive.IsConnected ? shape[place] : (byte)0);
            }
        }

        clock.Write(0x12, (byte)types);
        WriteChecksum(clock, last: drives[0].HasOwnShape ? 0x2D : 0x20);
    }

    // The sum from 10h on, the high byte first: to 20h as IBM's BIOS has it, or with the drives' own shapes.
    private static void WriteChecksum(Mc146818 clock, int last = 0x20)
    {
        int sum = 0;
        for (int address = 0x10; address <= last; address++) { sum += clock.Peek(address); }
        clock.Write(0x2E, (byte)(sum >> 8));
        clock.Write(0x2F, (byte)sum);
    }

    // 0 for none, 1 for 360 KB, 2 for 1.2 MB, 3 for 720 KB and 4 for 1.44 MB.
    private static int DriveType(IReadOnlyList<AtDriveKind> drives, int drive)
    {
        if (drive >= drives.Count) { return 0; }
        return drives[drive] switch
        {
            AtDriveKind.DoubleSided => 1,
            AtDriveKind.HighCapacity => 2,
            AtDriveKind.Inch35 => 3,
            _ => 4
        };
    }

    // Bit 0 for diskettes, 4 and 5 the display, 0 for one with a BIOS of its own, and 6 for a second drive.
    private static byte Equipment(AtOptions options)
    {
        int display = options.Adapter switch { PcAdapter.Cga => 0x20, PcAdapter.Mda => 0x30, _ => 0 };
        return (byte)(1 | display | (options.Drives.Count > 1 ? 0x40 : 0));
    }
}
