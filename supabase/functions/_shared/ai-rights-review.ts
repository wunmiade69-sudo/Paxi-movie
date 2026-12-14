export interface LicenceDocumentInput {
  filename: unknown;
  mimeType: unknown;
  base64: unknown;
}

export interface ValidatedLicenceDocument {
  filename: string;
  mimeType: string;
  base64: string;
  bytes: Uint8Array;
}

const MAX_DOCUMENT_BYTES = 8 * 1024 * 1024;

const SUPPORTED_DOCUMENTS: Record<string, { mimeType: string; extension: string }> = {
  "application/pdf": { mimeType: "application/pdf", extension: ".pdf" },
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document": {
    mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    extension: ".docx",
  },
  "application/msword": { mimeType: "application/msword", extension: ".doc" },
  "text/plain": { mimeType: "text/plain", extension: ".txt" },
};

export function validateLicenceDocument(input: LicenceDocumentInput): ValidatedLicenceDocument {
  if (typeof input.filename !== "string" || input.filename.trim().length < 1 || input.filename.length > 180) {
    throw new Error("Choose a licence document with a valid filename.");
  }
  if (typeof input.mimeType !== "string" || !SUPPORTED_DOCUMENTS[input.mimeType]) {
    throw new Error("Upload a PDF, Word document or plain text licence.");
  }
  if (typeof input.base64 !== "string" || input.base64.length < 8) {
    throw new Error("The licence document data is missing.");
  }

  const filename = input.filename.trim().replace(/[\\/\u0000-\u001f]/g, "_");
  const spec = SUPPORTED_DOCUMENTS[input.mimeType];
  if (!filename.toLowerCase().endsWith(spec.extension)) {
    throw new Error("The document filename and file type do not match.");
  }
  if (input.base64.length > Math.ceil((MAX_DOCUMENT_BYTES * 4) / 3) + 8) {
    throw new Error("Licence documents must be 8 MB or smaller.");
  }
  if (!/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(input.base64)) {
    throw new Error("The licence document is not valid Base64 data.");
  }

  let decoded: string;
  try {
    decoded = atob(input.base64);
  } catch {
    throw new Error("The licence document could not be decoded.");
  }
  const bytes = Uint8Array.from(decoded, (character) => character.charCodeAt(0));
  if (bytes.length === 0 || bytes.length > MAX_DOCUMENT_BYTES) {
    throw new Error("Licence documents must be between 1 byte and 8 MB.");
  }

  if (input.mimeType === "application/pdf") {
    const signature = new TextDecoder().decode(bytes.slice(0, 5));
    if (signature !== "%PDF-") throw new Error("The uploaded PDF file is invalid.");
  } else if (input.mimeType === "application/vnd.openxmlformats-officedocument.wordprocessingml.document") {
    if (bytes[0] !== 0x50 || bytes[1] !== 0x4b) throw new Error("The uploaded Word document is invalid.");
  } else if (input.mimeType === "application/msword") {
    const signature = Array.from(bytes.slice(0, 8)).map((value) => value.toString(16).padStart(2, "0")).join("");
    if (signature !== "d0cf11e0a1b11ae1") throw new Error("The uploaded Word document is invalid.");
  } else {
    try {
      new TextDecoder("utf-8", { fatal: true }).decode(bytes);
    } catch {
      throw new Error("The text licence must use valid UTF-8 encoding.");
    }
  }

  return { filename, mimeType: input.mimeType, base64: input.base64, bytes };
}

export async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  const digest = await crypto.subtle.digest("SHA-256", copy.buffer);
  return Array.from(new Uint8Array(digest)).map((value) => value.toString(16).padStart(2, "0")).join("");
}

export function extractResponsesOutputText(payload: unknown): string {
  if (!payload || typeof payload !== "object") return "";
  const response = payload as Record<string, unknown>;
  if (typeof response.output_text === "string") return response.output_text;

  const output = Array.isArray(response.output) ? response.output : [];
  const chunks: string[] = [];
  for (const item of output) {
    if (!item || typeof item !== "object") continue;
    const content = (item as Record<string, unknown>).content;
    if (!Array.isArray(content)) continue;
    for (const part of content) {
      if (!part || typeof part !== "object") continue;
      const value = part as Record<string, unknown>;
      if (value.type === "output_text" && typeof value.text === "string") chunks.push(value.text);
    }
  }
  return chunks.join("\n").trim();
}

export function validateStructuredReview(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new Error("The AI returned an invalid review report.");
  }
  const report = value as Record<string, unknown>;
  const recommendations = new Set([
    "ready_for_human_review",
    "needs_more_information",
    "high_risk_manual_review",
    "insufficient_evidence",
  ]);
  if (typeof report.summary !== "string" || report.summary.trim().length === 0) {
    throw new Error("The AI review did not include a summary.");
  }
  if (typeof report.recommendation !== "string" || !recommendations.has(report.recommendation)) {
    throw new Error("The AI review returned an unknown recommendation.");
  }
  if (typeof report.confidence !== "number" || !Number.isFinite(report.confidence) || report.confidence < 0 || report.confidence > 1) {
    throw new Error("The AI review returned an invalid confidence score.");
  }
  if (!Array.isArray(report.findings)) {
    throw new Error("The AI review did not include its findings.");
  }
  return report;
}
