// src/lib/supabaseClient.ts
import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

// Validasi env
if (
  typeof supabaseUrl !== "string" ||
  typeof supabaseKey !== "string" ||
  !supabaseUrl.includes("supabase.co") && !supabaseUrl.includes("localhost"))
 {
  throw new Error("❌ Supabase env tidak valid. Cek konfigurasi Vercel dan prefix VITE_");
}

// Inisialisasi Supabase client
// Header x-actor-id: id user login (custom_users) untuk log_transaksi,
// dibaca trigger log_all_changes() di database sebagai pelaku perubahan.
const fetchDenganActor: typeof fetch = (input, init) => {
  const headers = new Headers(init?.headers);
  try {
    const stored = localStorage.getItem("custom_user");
    if (stored) {
      const user = JSON.parse(stored);
      if (user?.id) headers.set("x-actor-id", String(user.id));
    }
  } catch {
    // abaikan: log tetap jalan tanpa pelaku
  }
  return fetch(input, { ...init, headers });
};

export const supabase = createClient(supabaseUrl, supabaseKey, {
  global: { fetch: fetchDenganActor },
});