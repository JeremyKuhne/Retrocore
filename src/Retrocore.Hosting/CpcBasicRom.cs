// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where one of the CPC's BASIC ROMs has what the debugger watches, and the code that tells the ROM.
/// </summary>
/// <param name="Places">The routines.</param>
/// <param name="PromptStart">The first byte of the prompt's code, where a line with a syntax error is edited.</param>
/// <param name="PromptEnd">The first byte after the prompt's code, which reads and stores typed lines.</param>
/// <param name="UpperRom">Where the firmware keeps the number of the selected upper ROM.</param>
/// <param name="Timers">Where BASIC's blocks for AFTER and EVERY start, after those for ON SQ.</param>
/// <param name="StatementCode">The bytes where a statement starts.</param>
/// <param name="ErrorCode">The bytes where an error is reported.</param>
/// <param name="PromptCode">The bytes where the prompt starts.</param>
internal sealed record CpcBasicRom(
    BasicRom Places,
    ushort PromptStart,
    ushort PromptEnd,
    ushort UpperRom,
    ushort Timers,
    byte[] StatementCode,
    byte[] ErrorCode,
    byte[] PromptCode);
