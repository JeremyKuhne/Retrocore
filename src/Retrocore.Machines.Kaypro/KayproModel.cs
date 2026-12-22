// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Kaypro;

/// <summary>
///  The Kaypro models.
/// </summary>
public enum KayproModel
{
    /// <summary>
    ///  The Kaypro II (1982): the 81-149C monitor ROM and single-sided drives.
    /// </summary>
    KayproII,

    /// <summary>
    ///  The first Kaypro 4, which Kaypro's manuals call the 4/83 (1983): the Kaypro II with the 81-232 monitor ROM and
    ///  double-sided drives, whose side the system port's bit 2 selects.
    /// </summary>
    Kaypro4
}
