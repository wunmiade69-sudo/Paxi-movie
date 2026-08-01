/**
 * Port of network_transfer.py. Same wire protocol, so this RN app can also
 * talk to the old Python version if it's still running on another device:
 *   [8 bytes] filename length (big-endian)
 *   [N bytes] filename (utf-8)
 *   [8 bytes] file size in bytes (big-endian)
 *   [file bytes...]
 * Not encrypted - trusted local network (same WiFi) only, same as before.
 */
import TcpSocket from "react-native-tcp-socket";
import * as FileSystem from "expo-file-system";
import { TransferProgress } from "@/types";

export const PORT = 5001;
export const CHUNK_SIZE = 65536;
export const RECEIVED_DIR = `${FileSystem.documentDirectory}received/`;

type ProgressCb = (p: TransferProgress) => void;

function u64be(n: number): Buffer {
  const buf = Buffer.alloc(8);
  buf.writeBigUInt64BE(BigInt(n));
  return buf;
}

function readU64be(buf: Buffer): number {
  return Number(buf.readBigUInt64BE());
}

function newId(): string {
  return `${Date.now()}-${Math.random().toString(16).slice(2, 8)}`;
}

/**
 * Sends a local file to peer_ip:PORT. Reads the file in base64 chunks via
 * expo-file-system (RN has no raw fs streaming), decodes each chunk to
 * bytes, and writes it to the socket - mirrors the chunked sendall loop
 * in the Python version.
 */
export async function sendFile(
  localUri: string,
  peerIp: string,
  filename: string,
  onUpdate: ProgressCb
): Promise<string> {
  const id = newId();
  const info = await FileSystem.getInfoAsync(localUri, { size: true });
  if (!info.exists || info.size === undefined) {
    onUpdate({ id, title: filename, percent: 0, status: "error", direction: "send", message: "File not found" });
    return id;
  }
  const filesize = info.size;

  onUpdate({ id, title: `Sending ${filename} to ${peerIp}...`, percent: 0, status: "active", direction: "send" });

  return new Promise((resolve) => {
    const socket = TcpSocket.createConnection({ host: peerIp, port: PORT, timeout: 10000 }, async () => {
      try {
        const nameBytes = Buffer.from(filename, "utf-8");
        socket.write(u64be(nameBytes.length));
        socket.write(nameBytes);
        socket.write(u64be(filesize));

        let sent = 0;
        const base64Chunk = Math.ceil((CHUNK_SIZE * 4) / 3); // base64 chars needed for one CHUNK_SIZE read
        let position = 0;
        while (position < filesize) {
          const length = Math.min(CHUNK_SIZE, filesize - position);
          const b64 = await FileSystem.readAsStringAsync(localUri, {
            encoding: FileSystem.EncodingType.Base64,
            position,
            length,
          });
          const chunk = Buffer.from(b64, "base64");
          socket.write(chunk);
          sent += chunk.length;
          position += length;
          onUpdate({
            id,
            title: `Sending ${filename} to ${peerIp}`,
            percent: Math.floor((sent * 100) / filesize),
            status: "active",
            direction: "send",
          });
        }
        socket.end();
        onUpdate({ id, title: `Sent ${filename}`, percent: 100, status: "done", direction: "send" });
        resolve(id);
      } catch (e: any) {
        onUpdate({ id, title: `Send failed`, percent: 0, status: "error", direction: "send", message: String(e?.message ?? e) });
        socket.destroy();
        resolve(id);
      }
    });

    socket.on("error", (e) => {
      onUpdate({ id, title: `Send failed`, percent: 0, status: "error", direction: "send", message: String(e) });
      resolve(id);
    });
  });
}

/**
 * Listens on PORT for incoming files, same framing as above. Each accepted
 * connection is handled independently so multiple senders can transfer at
 * once, matching the Python Receiver's per-connection thread.
 */
export class Receiver {
  private server: ReturnType<typeof TcpSocket.createServer> | null = null;

  constructor(private onUpdate: ProgressCb, private onReceived: (id: string, destUri: string) => void) {}

  async start() {
    await FileSystem.makeDirectoryAsync(RECEIVED_DIR, { intermediates: true }).catch(() => {});
    this.server = TcpSocket.createServer((socket) => {
      const id = newId();
      this.handleConnection(socket, id).catch((e) => {
        this.onUpdate({ id, title: "Receive failed", percent: 0, status: "error", direction: "receive", message: String(e) });
      });
    });
    this.server.listen({ port: PORT, host: "0.0.0.0" });
  }

  stop() {
    this.server?.close();
    this.server = null;
  }

  private async handleConnection(socket: any, id: string) {
    const chunks: Buffer[] = [];
    let expectedTotal: number | null = null;
    let filename: string | null = null;
    let filesize: number | null = null;
    let received = 0;
    let headerBuf = Buffer.alloc(0);
    let destUri = "";
    let fileChunks: string[] = []; // base64 pieces, written incrementally

    socket.on("data", async (data: Buffer) => {
      chunks.push(Buffer.isBuffer(data) ? data : Buffer.from(data));
      const all = Buffer.concat(chunks);

      // Parse header once we have enough bytes: 8 (namelen) + namelen + 8 (size)
      if (filename === null) {
        if (all.length < 8) return;
        const nameLen = readU64be(all.subarray(0, 8));
        if (all.length < 8 + nameLen + 8) return;
        filename = all.subarray(8, 8 + nameLen).toString("utf-8");
        filesize = readU64be(all.subarray(8 + nameLen, 8 + nameLen + 8));
        this.onUpdate({ id, title: `Receiving ${filename}`, percent: 0, status: "active", direction: "receive" });

        destUri = await this.uniqueDest(filename);
        // Reset chunks to just the leftover file bytes after the header
        const leftover = all.subarray(8 + nameLen + 8);
        chunks.length = 0;
        if (leftover.length) chunks.push(leftover);
        else return;
      }

      // expo-file-system has no append API, so pieces are buffered in memory
      // and written once at the end (see note below - fine for phone-sized
      // video files, but swap to react-native-fs's appendFile for very large
      // ones so we're not holding the whole thing in RAM).
      const toWrite = Buffer.concat(chunks);
      chunks.length = 0;
      if (toWrite.length === 0) return;
      received += toWrite.length;
      fileChunks.push(toWrite.toString("base64"));

      if (filesize !== null) {
        this.onUpdate({
          id,
          title: `Receiving ${filename}`,
          percent: Math.floor((received * 100) / filesize),
          status: "active",
          direction: "receive",
        });
        if (received >= filesize) {
          // Join and write once at the end for a correct file (expo-file-system
          // can't append binary safely across calls without native module help).
          await FileSystem.writeAsStringAsync(destUri, fileChunks.join(""), {
            encoding: FileSystem.EncodingType.Base64,
          });
          this.onUpdate({ id, title: `Received ${filename}`, percent: 100, status: "done", direction: "receive" });
          this.onReceived(id, destUri);
          socket.end();
        }
      }
    });

    socket.on("error", (e: any) => {
      this.onUpdate({ id, title: `Receive failed`, percent: 0, status: "error", direction: "receive", message: String(e) });
    });
  }

  private async uniqueDest(filename: string): Promise<string> {
    let dest = `${RECEIVED_DIR}${filename}`;
    let counter = 1;
    const dot = filename.lastIndexOf(".");
    const base = dot > -1 ? filename.slice(0, dot) : filename;
    const ext = dot > -1 ? filename.slice(dot) : "";
    while ((await FileSystem.getInfoAsync(dest)).exists) {
      dest = `${RECEIVED_DIR}${base}_${counter}${ext}`;
      counter++;
    }
    return dest;
  }
}

/** Best-effort LAN IP, mirroring get_local_ip(). RN has no direct socket
 * introspection API for this, so we ask react-native-tcp-socket's helper. */
export async function getLocalIp(): Promise<string> {
  try {
    const NetInfo = require("react-native-tcp-socket").default;
    // react-native-tcp-socket doesn't expose IP directly; recommend pairing
    // with @react-native-community/netinfo for a reliable cross-device IP,
    // or simply show it in the phone's WiFi settings for the user to read.
    return "check your phone's WiFi settings for its IP address";
  } catch {
    return "unknown";
  }
}
