export interface VideoItem {
  id: string; // MediaLibrary asset id, or a synthetic id for network/received files
  uri: string; // playable uri (file:// or http(s)://)
  filename: string;
  durationSec: number;
  sizeBytes?: number;
  thumbnailUri?: string;
  addedAt: number; // epoch ms
  source: "library" | "received" | "network";
}

export type RepeatMode = "off" | "one" | "all";

export interface SubtitleCue {
  startSec: number;
  endSec: number;
  text: string;
}

export interface TransferProgress {
  id: string;
  title: string;
  percent: number; // 0-100
  status: "active" | "done" | "error";
  direction: "send" | "receive";
  message?: string;
}

export interface AudioTrackOption {
  index: number;
  language?: string;
  title?: string;
  selected: boolean;
}
