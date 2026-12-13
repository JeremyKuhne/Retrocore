// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  A IIe bus as debug modules read it.
/// </summary>
/// <param name="bus">The bus.</param>
internal sealed class Apple2TestMemory(Apple2Bus bus) : IDebugMemory
{
    /// <inheritdoc/>
    public byte Peek(uint address) => bus.Peek((ushort)address);

    /// <inheritdoc/>
    public Enum ReadArea(uint address) => bus.ReadArea((ushort)address);
}
