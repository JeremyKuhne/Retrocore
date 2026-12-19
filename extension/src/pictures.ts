// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * The last pictures a debug session's frames carried: the main display's, and each other display's, such as the 128's
 * 80-column screen. A running frame whose picture has not changed leaves out its pixels, so a display panel that opens
 * after the picture was sent gets it from here.
 */
export class PictureCache {
    private pixels: string | undefined;
    private readonly others = new Map<string, string>();

    /**
     * Notes a retro/frame body's pictures and returns the body to post: as it is, or with the last pictures added
     * when the panel is new, or has just moved to this session (fill), and the frame has none.
     */
    frame(body: unknown, fill: boolean): unknown {
        if (typeof body !== "object" || body === null || !("video" in body)) return body;
        const video = body.video;
        if (typeof video !== "object" || video === null) return body;
        const displays = "displays" in body && Array.isArray(body.displays) ? body.displays as unknown[] : [];
        for (const entry of displays.slice(1)) {
            const pixels = otherPixels(entry);
            if (pixels !== undefined) this.others.set(pixels.id, pixels.pixels);
        }
        const hasPixels = "pixels" in video && typeof video.pixels === "string";
        if (hasPixels) this.pixels = video.pixels as string;
        if (!fill) return body;
        const filledDisplays = displays.map((entry, index) => index === 0 ? entry : withOtherPixels(entry, this.others));
        const changed = filledDisplays.some((entry, index) => entry !== displays[index]);
        if (hasPixels && !changed) return body;
        return {
            ...body,
            ...(hasPixels || this.pixels === undefined ? {} : { video: { ...video, pixels: this.pixels } }),
            ...(changed ? { displays: filledDisplays } : {})
        };
    }
}

// A display entry's id and pixels, when it carries both.
function otherPixels(entry: unknown): { id: string; pixels: string } | undefined {
    if (typeof entry !== "object" || entry === null || !("id" in entry) || typeof entry.id !== "string") return undefined;
    if (!("video" in entry) || typeof entry.video !== "object" || entry.video === null) return undefined;
    const video = entry.video;
    return "pixels" in video && typeof video.pixels === "string" ? { id: entry.id, pixels: video.pixels } : undefined;
}

// A display entry with its kept pixels added, when it has a video without them; else the entry itself.
function withOtherPixels(entry: unknown, kept: Map<string, string>): unknown {
    if (typeof entry !== "object" || entry === null || !("id" in entry) || typeof entry.id !== "string") return entry;
    if (!("video" in entry) || typeof entry.video !== "object" || entry.video === null || "pixels" in entry.video) return entry;
    const pixels = kept.get(entry.id);
    return pixels === undefined ? entry : { ...entry, video: { ...entry.video, pixels } };
}
