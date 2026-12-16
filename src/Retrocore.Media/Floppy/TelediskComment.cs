// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  A Teledisk image's comment, which <see cref="TelediskFormat.ReadComment"/> reads.
/// </summary>
/// <param name="Created">When the image was made, as its comment records it.</param>
/// <param name="Text">The comment's lines, each ended by a line feed but the last.</param>
public sealed record TelediskComment(DateTime Created, string Text);
