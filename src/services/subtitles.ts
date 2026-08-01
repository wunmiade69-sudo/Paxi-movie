import * as FileSystem from "expo-file-system";
import { SubtitleCue } from "@/types";

/** Parses "HH:MM:SS,mmm" (SRT timestamp format) into seconds. */
function timestampToSeconds(ts: string): number {
  const m = ts.trim().match(/(\d+):(\d{2}):(\d{2})[,.](\d{3})/);
  if (!m) return 0;
  const [, h, mi, s, ms] = m;
  return Number(h) * 3600 + Number(mi) * 60 + Number(s) + Number(ms) / 1000;
}

/** Direct port of subtitles.parse_srt: splits on blank-line-separated blocks. */
export function parseSrt(content: string): SubtitleCue[] {
  const cues: SubtitleCue[] = [];
  const blocks = content.replace(/\r\n/g, "\n").split(/\n\s*\n/);

  for (const block of blocks) {
    const lines = block.split("\n").filter((l) => l.trim().length > 0);
    if (lines.length < 2) continue;

    // First line is an index number, second is "start --> end", rest is text.
    let timeLineIdx = 0;
    if (/^\d+$/.test(lines[0].trim())) timeLineIdx = 1;

    const timeLine = lines[timeLineIdx];
    const arrow = timeLine.split("-->");
    if (arrow.length !== 2) continue;

    const startSec = timestampToSeconds(arrow[0]);
    const endSec = timestampToSeconds(arrow[1]);
    const text = lines.slice(timeLineIdx + 1).join("\n").trim();
    if (text) cues.push({ startSec, endSec, text });
  }
  return cues;
}

export async function parseSrtFile(path: string): Promise<SubtitleCue[]> {
  const content = await FileSystem.readAsStringAsync(path);
  return parseSrt(content);
}

/** Given a video path, look for a same-name .srt next to it (movie.mp4 -> movie.srt). */
export async function findSubtitleFor(videoUri: string): Promise<string | null> {
  const withoutExt = videoUri.replace(/\.[^./]+$/, "");
  const candidate = `${withoutExt}.srt`;
  try {
    const info = await FileSystem.getInfoAsync(candidate);
    return info.exists ? candidate : null;
  } catch {
    return null;
  }
}

/** Returns the cue text active at the given playback position, or "" if none. */
export function activeCueText(cues: SubtitleCue[], positionSec: number): string {
  for (const cue of cues) {
    if (positionSec >= cue.startSec && positionSec <= cue.endSec) return cue.text;
  }
  return "";
}
