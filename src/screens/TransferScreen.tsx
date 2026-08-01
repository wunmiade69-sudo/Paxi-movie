import React, { useState, useRef, useEffect } from "react";
import { View, Text, TextInput, TouchableOpacity, FlatList, StyleSheet, Alert } from "react-native";
import * as DocumentPicker from "expo-document-picker";
import { useNavigation } from "@react-navigation/native";
import { Receiver, sendFile, PORT } from "@/services/transfer";
import { TransferRowView } from "@/components/TransferRow";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { TransferProgress } from "@/types";

export default function TransferScreen() {
  const navigation = useNavigation<any>();
  const addVideo = useLibraryStore((s) => s.addVideo);
  const setQueue = usePlayerStore((s) => s.setQueue);

  const [peerIp, setPeerIp] = useState("");
  const [receiving, setReceiving] = useState(false);
  const [rows, setRows] = useState<Record<string, TransferProgress>>({});
  const receiverRef = useRef<Receiver | null>(null);

  const upsertRow = (p: TransferProgress) => {
    setRows((prev) => ({ ...prev, [p.id]: p }));
    if (p.status !== "active") {
      setTimeout(() => setRows((prev) => { const { [p.id]: _, ...rest } = prev; return rest; }), 3000);
    }
  };

  useEffect(() => () => receiverRef.current?.stop(), []);

  const pickAndSend = async () => {
    if (!peerIp.trim()) return Alert.alert("Enter the receiving phone's IP first");
    const result = await DocumentPicker.getDocumentAsync({ type: "video/*" });
    if (result.canceled || !result.assets?.[0]) return;
    const asset = result.assets[0];
    sendFile(asset.uri, peerIp.trim(), asset.name, upsertRow);
  };

  const toggleReceiving = async () => {
    if (receiving) {
      receiverRef.current?.stop();
      receiverRef.current = null;
      setReceiving(false);
      return;
    }
    const receiver = new Receiver(upsertRow, (id, destUri) => {
      addVideo({
        id: `received-${id}`,
        uri: destUri,
        filename: destUri.split("/").pop() || "received video",
        durationSec: 0,
        addedAt: Date.now(),
        source: "received",
      });
      Alert.alert("Received", "New video added to your library - tap to play it there, or from Library now.");
    });
    await receiver.start();
    receiverRef.current = receiver;
    setReceiving(true);
  };

  return (
    <View style={styles.container}>
      <Text style={styles.sectionTitle}>Send</Text>
      <TextInput
        style={styles.input}
        placeholder="Peer IP address, e.g. 192.168.1.42"
        placeholderTextColor="#666"
        value={peerIp}
        onChangeText={setPeerIp}
        autoCapitalize="none"
      />
      <TouchableOpacity style={styles.button} onPress={pickAndSend}>
        <Text style={styles.buttonText}>Pick a video & send</Text>
      </TouchableOpacity>

      <Text style={[styles.sectionTitle, { marginTop: 24 }]}>Receive</Text>
      <TouchableOpacity style={[styles.button, receiving && styles.buttonActive]} onPress={toggleReceiving}>
        <Text style={styles.buttonText}>{receiving ? `Listening on port ${PORT} - tap to stop` : "Start receiving"}</Text>
      </TouchableOpacity>
      <Text style={styles.hint}>
        Both phones must be on the same WiFi. Find this phone's IP in WiFi settings and give it to the sender.
      </Text>

      <FlatList
        style={{ marginTop: 16 }}
        data={Object.values(rows)}
        keyExtractor={(item) => item.id}
        renderItem={({ item }) => <TransferRowView item={item} />}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: "#0b0b0f", padding: 16 },
  sectionTitle: { color: "#e8e8ea", fontSize: 15, fontWeight: "600", marginBottom: 8 },
  input: { backgroundColor: "#1c1c22", color: "#fff", borderRadius: 8, paddingHorizontal: 12, paddingVertical: 10, marginBottom: 10 },
  button: { backgroundColor: "#5b8def", borderRadius: 8, paddingVertical: 12, alignItems: "center" },
  buttonActive: { backgroundColor: "#30a46c" },
  buttonText: { color: "#fff", fontWeight: "600" },
  hint: { color: "#8a8a92", fontSize: 12, marginTop: 8 },
});
