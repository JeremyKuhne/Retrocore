// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Four values, one for each of a sound chip's channels, held in the chip itself rather than in an array of their
///  own.
/// </summary>
/// <typeparam name="T">The value.</typeparam>
[InlineArray(4)]
internal struct FourChannels<T>
{
    private T _channel;
}
