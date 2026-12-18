// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Says whether a display's pixels have changed since a frame last carried them.
/// </summary>
/// <param name="index">The display's index in <see cref="IDebugTarget.Displays"/>.</param>
/// <param name="pixels">Its RGBA pixels now.</param>
/// <returns>Whether to send them.</returns>
internal delegate bool DisplayPixelsChanged(int index, ReadOnlySpan<byte> pixels);
