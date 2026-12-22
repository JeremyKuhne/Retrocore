// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A part of an image that a change differs in.
/// </summary>
/// <param name="Offset">Where it starts.</param>
/// <param name="Before">What was there, up to the image's end.</param>
/// <param name="After">What is there after it.</param>
internal sealed record ImageDifference(int Offset, byte[] Before, byte[] After);
