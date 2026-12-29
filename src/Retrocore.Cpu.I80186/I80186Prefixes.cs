// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  The prefixes of an instruction other than a segment override.
/// </summary>
[Flags]
internal enum I80186Prefixes : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  <c>LOCK</c>.
    /// </summary>
    Lock = 1,

    /// <summary>
    ///  <c>REP</c> or <c>REPE</c>.
    /// </summary>
    Repeat = 2,

    /// <summary>
    ///  <c>REPNE</c>.
    /// </summary>
    RepeatNotEqual = 4
}
