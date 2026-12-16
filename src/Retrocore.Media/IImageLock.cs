// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A medium whose image can keep its lock, as a WOZ, a 2MG, a JV3, a DMK and an ATR do, so that changing the lock is
///  a change to save while it comes from such an image.
/// </summary>
public interface IImageLock : IMedium
{
    /// <summary>
    ///  Gets or sets whether the image the medium comes from keeps its lock; while it does, changing
    ///  <see cref="IMedium.IsWriteProtected"/> marks the medium changed.
    /// </summary>
    bool LockInImage { get; set; }
}
