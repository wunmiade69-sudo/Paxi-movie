import {
  extractResponsesOutputText,
  validateLicenceDocument,
  validateStructuredReview,
} from "./ai-rights-review.ts";

function assert(condition: boolean, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

function assertThrows(run: () => unknown, expected: string): void {
  try {
    run();
  } catch (error) {
    assert(error instanceof Error && error.message.includes(expected), "Unexpected validation error.");
    return;
  }
  throw new Error("Expected the operation to throw.");
}

Deno.test("validates a PDF licence file", () => {
  const file = validateLicenceDocument({
    filename: "licence.pdf",
    mimeType: "application/pdf",
    base64: "JVBERi0xLjQK",
  });
  assert(file.filename === "licence.pdf", "Filename should be preserved.");
  assert(file.bytes.length > 0, "PDF bytes should be decoded.");
});

Deno.test("validates DOCX and text licence files", () => {
  const docx = validateLicenceDocument({
    filename: "licence.docx",
    mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    base64: "UEsDBA==",
  });
  const text = validateLicenceDocument({
    filename: "licence.txt",
    mimeType: "text/plain",
    base64: "aGVsbG8=",
  });
  assert(docx.bytes[0] === 0x50 && docx.bytes[1] === 0x4b, "DOCX ZIP signature should be checked.");
  assert(new TextDecoder().decode(text.bytes) === "hello", "Text document should decode as UTF-8.");
});

Deno.test("rejects mismatched filenames and MIME types", () => {
  assertThrows(() => validateLicenceDocument({
    filename: "licence.pdf",
    mimeType: "text/plain",
    base64: "aGVsbG8=",
  }), "filename and file type");
});

Deno.test("rejects unsupported or malformed documents", () => {
  assertThrows(() => validateLicenceDocument({
    filename: "licence.exe",
    mimeType: "application/octet-stream",
    base64: "aGVsbG8=",
  }), "PDF, Word document");
  assertThrows(() => validateLicenceDocument({
    filename: "licence.pdf",
    mimeType: "application/pdf",
    base64: "aGVsbG8=",
  }), "PDF file is invalid");
});

Deno.test("extracts text from a Responses API output payload", () => {
  const text = extractResponsesOutputText({
    output: [{
      type: "message",
      content: [{ type: "output_text", text: "{\"recommendation\":\"needs_more_information\"}" }],
    }],
  });
  assert(text.includes("needs_more_information"), "Output text should be extracted.");
});

Deno.test("validates structured review recommendations", () => {
  const report = validateStructuredReview({
    summary: "The licence needs a territory clarification.",
    recommendation: "needs_more_information",
    confidence: 0.92,
    findings: [],
  });
  assert(report.recommendation === "needs_more_information", "Recommendation should be preserved.");
  assertThrows(() => validateStructuredReview({
    summary: "Invalid result",
    recommendation: "approve",
    confidence: 1.2,
    findings: [],
  }), "unknown recommendation");
});
