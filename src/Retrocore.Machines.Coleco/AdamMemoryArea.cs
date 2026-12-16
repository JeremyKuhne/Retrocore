// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  What an address reaches on the Adam, as the MIOC's memory map register sets it.
/// </summary>
public enum AdamMemoryArea
{
    /// <summary>
    ///  SmartWriter's ROMs, at <c>$0000</c>-<c>$5FFF</c> in the lower 32K's first setting.
    /// </summary>
    SmartWriter,

    /// <summary>
    ///  EOS's ROM, at <c>$6000</c>-<c>$7FFF</c> beside SmartWriter: its first half with EOS enabled, else its second.
    /// </summary>
    Eos,

    /// <summary>
    ///  The 64K of RAM.
    /// </summary>
    Ram,

    /// <summary>
    ///  OS7, the ColecoVision's ROM, at <c>$0000</c>-<c>$1FFF</c> in the lower 32K's last setting.
    /// </summary>
    Os7,

    /// <summary>
    ///  An expansion ROM, or the memory expander's RAM without the expander: it reads <c>$FF</c>.
    /// </summary>
    Expansion,

    /// <summary>
    ///  The cartridge, at <c>$8000</c>-<c>$FFFF</c>.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The 64K memory expander's RAM: its lower half in the lower 32K's expansion RAM setting, its upper half in the
    ///  upper 32K's.
    /// </summary>
    ExpanderRam
}
