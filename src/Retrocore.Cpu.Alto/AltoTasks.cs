// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The standard Alto's task numbers, 0 the lowest priority (<i>Alto Hardware Manual</i>, May 1979, appendix D).
///  Tasks 1, 2, 3, 5, 6 and 17B are unused in the standard machine; the Trident controller, an option, has 3 and 17B.
/// </summary>
public static class AltoTasks
{
    /// <summary>
    ///  The number of tasks.
    /// </summary>
    public const int Count = 16;

    /// <summary>
    ///  The emulator, always requesting wakeup.
    /// </summary>
    public const int Emulator = 0;

    /// <summary>
    ///  The Orbit, the image generator for laser printers (Sproull, <i>Programmer's Guide to Orbit, the ROS Adapter, and
    ///  the Dover Printer</i>, section 1.9).
    /// </summary>
    public const int Orbit = 1;

    /// <summary>
    ///  The Trident controller's output task (Bates, <i>Trident disk for the Alto</i>, section 7).
    /// </summary>
    public const int TridentOutput = 3;

    /// <summary>
    ///  KSEC, the disk sector task.
    /// </summary>
    public const int DiskSector = 4;

    /// <summary>
    ///  ETHER, the Ethernet task.
    /// </summary>
    public const int Ethernet = 7;

    /// <summary>
    ///  MRT (10B), the memory refresh task, woken every 38.08 µs.
    /// </summary>
    public const int MemoryRefresh = 8;

    /// <summary>
    ///  DWT (11B), the display word task.
    /// </summary>
    public const int DisplayWord = 9;

    /// <summary>
    ///  CURT (12B), the cursor task.
    /// </summary>
    public const int Cursor = 10;

    /// <summary>
    ///  DHT (13B), the display horizontal task.
    /// </summary>
    public const int DisplayHorizontal = 11;

    /// <summary>
    ///  DVT (14B), the display vertical task, woken every 16.666 ms.
    /// </summary>
    public const int DisplayVertical = 12;

    /// <summary>
    ///  PART (15B), the parity task, woken by a parity error.
    /// </summary>
    public const int Parity = 13;

    /// <summary>
    ///  KWD (16B), the disk word task.
    /// </summary>
    public const int DiskWord = 14;

    /// <summary>
    ///  The Trident controller's input task (17B), the highest priority.
    /// </summary>
    public const int TridentInput = 15;
}
