/**
 * Network streaming for the player.
 *
 * URL (http/https/rtsp): works immediately - react-native-video plays a
 * remote `uri` exactly like a local file, nothing extra needed.
 *
 * FTP: implemented below with a minimal client over react-native-tcp-socket
 * (USER/PASS/PASV/LIST/RETR). Good enough for "browse a folder and download
 * a video to play", which covers the common home-NAS/FTP-server case.
 *
 * SMB: intentionally NOT implemented. SMB2/3 is a binary protocol with
 * authentication, signing, and session/tree-connect state machines that
 * realistically need a native library (e.g. Android's jcifs-ng) rather than
 * a pure-JS client over a raw socket - there isn't a maintained RN package
 * for it. If SMB turns out to matter to your users, the practical route is
 * a small native Android module wrapping jcifs-ng, exposed as a Turbo/Native
 * Module. Flagging this now rather than shipping something that looks done
 * but silently fails on real SMB shares.
 */
import TcpSocket from "react-native-tcp-socket";

export interface FtpEntry {
  name: string;
  isDirectory: boolean;
  sizeBytes: number;
}

interface FtpSessionOpts {
  host: string;
  port?: number;
  user?: string;
  password?: string;
}

/** Extremely small FTP client: enough to log in, list a directory, and
 * download one file via passive mode. Not a general-purpose FTP library. */
export class FtpClient {
  private control: any;
  private opts: Required<FtpSessionOpts>;

  constructor(opts: FtpSessionOpts) {
    this.opts = { port: 21, user: "anonymous", password: "anonymous@", ...opts };
  }

  private send(cmd: string): void {
    this.control.write(cmd + "\r\n");
  }

  private waitFor(matcher: (line: string) => boolean, timeoutMs = 8000): Promise<string> {
    return new Promise((resolve, reject) => {
      let buf = "";
      const timeout = setTimeout(() => reject(new Error("FTP command timed out")), timeoutMs);
      const onData = (data: Buffer) => {
        buf += data.toString("utf-8");
        if (matcher(buf)) {
          clearTimeout(timeout);
          this.control.off("data", onData);
          resolve(buf);
        }
      };
      this.control.on("data", onData);
    });
  }

  async connect(): Promise<void> {
    await new Promise<void>((resolve, reject) => {
      this.control = TcpSocket.createConnection({ host: this.opts.host, port: this.opts.port }, () => resolve());
      this.control.on("error", reject);
    });
    await this.waitFor((l) => /^220/m.test(l));
    this.send(`USER ${this.opts.user}`);
    await this.waitFor((l) => /^33\d/m.test(l) || /^230/m.test(l));
    this.send(`PASS ${this.opts.password}`);
    await this.waitFor((l) => /^230/m.test(l));
    this.send("TYPE I"); // binary mode
    await this.waitFor((l) => /^200/m.test(l));
  }

  /** Parses the (host,port) tuple out of a PASV response like:
   * "227 Entering Passive Mode (192,168,1,10,200,15)." */
  private async enterPassive(): Promise<{ host: string; port: number }> {
    this.send("PASV");
    const resp = await this.waitFor((l) => /^227/m.test(l));
    const m = resp.match(/\((\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\)/);
    if (!m) throw new Error("Couldn't parse PASV response");
    const [, a, b, c, d, p1, p2] = m.map(Number) as unknown as number[];
    return { host: `${a}.${b}.${c}.${d}`, port: p1 * 256 + p2 };
  }

  async list(path = "."): Promise<FtpEntry[]> {
    const data = await this.enterPassive();
    const lines: string[] = [];
    const dataSocket = TcpSocket.createConnection({ host: data.host, port: data.port }, () => {
      this.send(`LIST ${path}`);
    });
    await new Promise<void>((resolve, reject) => {
      let buf = "";
      dataSocket.on("data", (d: Buffer) => (buf += d.toString("utf-8")));
      dataSocket.on("close", () => {
        lines.push(...buf.split("\r\n").filter(Boolean));
        resolve();
      });
      dataSocket.on("error", reject);
    });
    await this.waitFor((l) => /^226/m.test(l));

    return lines.map((line) => {
      // Typical unix LIST format: "drwxr-xr-x  2 user group 4096 Jan 1 00:00 name"
      const parts = line.trim().split(/\s+/);
      const isDirectory = line.startsWith("d");
      const sizeBytes = Number(parts[4]) || 0;
      const name = parts.slice(8).join(" ");
      return { name, isDirectory, sizeBytes };
    });
  }

  /** Downloads a file to a local destination path, reporting progress. */
  async download(remotePath: string, destUri: string, onProgress?: (received: number) => void): Promise<void> {
    const FileSystem = await import("expo-file-system");
    const data = await this.enterPassive();
    const chunks: Buffer[] = [];
    let received = 0;

    const dataSocket = TcpSocket.createConnection({ host: data.host, port: data.port }, () => {
      this.send(`RETR ${remotePath}`);
    });
    await new Promise<void>((resolve, reject) => {
      dataSocket.on("data", (d: Buffer) => {
        const buf = Buffer.isBuffer(d) ? d : Buffer.from(d);
        chunks.push(buf);
        received += buf.length;
        onProgress?.(received);
      });
      dataSocket.on("close", () => resolve());
      dataSocket.on("error", reject);
    });
    await this.waitFor((l) => /^226/m.test(l));

    const all = Buffer.concat(chunks);
    await FileSystem.writeAsStringAsync(destUri, all.toString("base64"), {
      encoding: FileSystem.EncodingType.Base64,
    });
  }

  disconnect(): void {
    try {
      this.send("QUIT");
      this.control.destroy();
    } catch {
      /* ignore */
    }
  }
}
