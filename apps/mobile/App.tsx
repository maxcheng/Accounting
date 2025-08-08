import React, { useState } from "react";
import { ScrollView, Text, TextInput, Button, View } from "react-native";
import axios from "axios";

export default function App() {
  const [voucherNo, setVoucherNo] = useState("JV-2025-0001");
  const [message, setMessage] = useState("");

  const postEntry = async () => {
    try {
      const resp = await axios.post("http://localhost:8080/v1/ledger/entries", {
        tenant_id: "00000000-0000-0000-0000-000000000001",
        voucher_no: voucherNo,
        date: "2025-08-08",
        currency: "TWD",
        lines: [
          { account_code: "1101", debit: 1000, credit: 0, remark: "" },
          { account_code: "4101", debit: 0, credit: 1000, remark: "" },
        ],
      });
      setMessage(JSON.stringify(resp.data));
    } catch (err: any) {
      setMessage(err.message);
    }
  };

  return (
    <ScrollView style={{ padding: 16, marginTop: 50 }}>
      <Text style={{ fontSize: 24, fontWeight: "600" }}>GL Demo</Text>
      <Text>Voucher Number</Text>
      <TextInput
        value={voucherNo}
        onChangeText={setVoucherNo}
        style={{ borderWidth: 1, padding: 8, marginVertical: 8 }}
      />
      <Button title="Post Entry" onPress={postEntry} />
      <View style={{ marginTop: 16 }}>
        <Text selectable>{message}</Text>
      </View>
    </ScrollView>
  );
}