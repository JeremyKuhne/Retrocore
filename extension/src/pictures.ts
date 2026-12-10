// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * The last picture a debug session's frames carried. A running frame whose picture has not changed leaves out its
 * pixels, so a display panel that opens after the picture was sent gets it from here.
 */
export class PictureCache {
    private pixels: string | undefined;

    /**
     * Notes a retro/frame body's picture and returns the body to post: as it is, or with the last picture added
     * when the panel is new, or has just moved to this session (fill), and the frame has none.
     */
    frame(body: unknown, fill: boolean): unknown {
        if (typeof body !== "object" || body === null || !("video" in body)) return body;
        const video = body.video;
        if (typeof video !== "object" || video === null) return body;
        if ("pixels" in video && typeof video.pixels === "string") {
            this.pixels = video.pixels;
            return body;
        }
        if (!fill || this.pixels === undefined) return body;
        return { ...body, video: { ...video, pixels: this.pixels } };
    }
}
