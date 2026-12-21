// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Checks whether a suspended call frame's return address is still where its push put it.
/// </summary>
/// <param name="frame">The frame to inspect.</param>
/// <returns><see langword="true"/> when the return address on the stack is unchanged.</returns>
internal delegate bool FrameIntact(in CallFrame frame);
