import React, { useState } from "react";
import { View, Text, TextInput, TouchableOpacity, FlatList, StyleSheet, Alert } from "react-native";
import { useNavigation } from "@react-navigation/native";
import * as FileSystem from "expo-file-system";
import { FtpClient, FtpEntry } from "@/services/networkStream";
import { usePlayerStore } from "@/store/playerStore";

export default function NetworkStreamScreen() {
  const navigation = useNavigation<any>();
  const setQueue = usePlayerStore((s) => s.setQueue);

  const [url, setUrl] = useState("");
  const [ftpHost, setFtpHost] = useState("");
  const [ftpUser, setFtpUser] = useState("");
  const [ftpPass, setFtpPass] = useState("");
  const [entries, setEntries] = useState<FtpEntry[]>([]);
  const [client, setClient] = useState<FtpClient | null>(null);
  const [busy, setBusy] = useState(false);

  const playUrl = () => {
    if (!url.trim()) return;
    setQueue(
      [{ id: `url-${Date.now()}`, uri: url.trim(), filename: url.trim(), durationSec: 0, addedAt: Date.now(), source: "network" }],
      0
    );
    navigation.navigate("Player");
  };

  const connectFtp = async () => {
    if (!ftpHost.trim()) return Alert.alert("Enter an FTP host");
    setBusy(true);
    try {
      const c = new FtpClient({ host: ftpHost.trim(), user: ftpUser || undefined, password: ftpPass || undefined });
      await c.connect();
      const list = await c.list(".");
      setClient(c);
      setEntries(list);
    } catch (e: any) {
      Alert.alert("FTP connection failed", String(e?.message ?? e));
    } finally {
      setBusy(false);
    }
  };

  const downloadAndPlay = async (entry: FtpEntry) => {
    if (!client) return;
    setBusy(true);
    try {
      const dest = `${FileSystem.cacheDirectory}${entry.name}`;
      await client.download(entry.name, dest);
      setQueue([{ id: `ftp-${entry.name}`, uri: dest, filename: entry.name, durationSec: 0, addedAt: Date.now(), source: "network" }], 0);
      navigation.navigate("Player");
    } catch (e: any) {
      Alert.alert("Download failed", String(e?.message ?? e));
    } finally {
      setBusy(false);
    }
  };

  return (
    <View style={styles.container}>
      <Text style={styles.sectionTitle}>Stream from URL</Text>
      <TextInput
        style={styles.input}
        placeholder="https://example.com/video.mp4"
        placeholderTextColor="#666"
        value={url}
        onChangeText={setUrl}
        autoCapitalize="none"
      />
      <TouchableOpacity style={styles.button} onPress={playUrl}>
        <Text style={styles.buttonText}>Play</Text>
      </TouchableOpacity>

      <Text style={[styles.sectionTitle, { marginTop: 24 }]}>FTP server</Text>
      <TextInput style={styles.input} placeholder="Host or IP" placeholderTextColor="#666" value={ftpHost} onChangeText={setFtpHost} autoCapitalize="none" />
      <TextInput style={styles.input} placeholder="Username (optional)" placeholderTextColor="#666" value={ftpUser} onChangeText={setFtpUser} autoCapitalize="none" />
      <TextInput style={styles.input} placeholder="Password (optional)" placeholderTextColor="#666" value={ftpPass} onChangeText={setFtpPass} secureTextEntry />
      <TouchableOpacity style={styles.button} onPress={connectFtp} disabled={busy}>
        <Text style={styles.buttonText}>{busy ? "Working..." : "Connect & list files"}</Text>
      </TouchableOpacity>

      <FlatList
        style={{ marginTop: 12 }}
        data={entries}
        keyExtractor={(e) => e.name}
        renderItem={({ item }) => (
          <TouchableOpacity style={styles.row} onPress={() => !item.isDirectory && downloadAndPlay(item)}>
            <Text style={styles.rowText}>{item.isDirectory ? "📁" : "🎬"} {item.name}</Text>
          </TouchableOpacity>
        )}
      />

      <Text style={styles.hint}>
        SMB shares aren't supported yet - it needs a native module (see networkStream.ts for the plan). FTP and
        direct URLs both work now.
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: "#0b0b0f", padding: 16 },
  sectionTitle: { color: "#e8e8ea", fontSize: 15, fontWeight: "600", marginBottom: 8 },
  input: { backgroundColor: "#1c1c22", color: "#fff", borderRadius: 8, paddingHorizontal: 12, paddingVertical: 10, marginBottom: 10 },
  button: { backgroundColor: "#5b8def", borderRadius: 8, paddingVertical: 12, alignItems: "center" },
  buttonText: { color: "#fff", fontWeight: "600" },
  row: { paddingVertical: 10, borderBottomWidth: StyleSheet.hairlineWidth, borderBottomColor: "#222" },
  rowText: { color: "#e8e8ea" },
  hint: { color: "#8a8a92", fontSize: 12, marginTop: 16 },
});
