// Optional auth starter. Load this module after config.js.
// Uses Supabase JS v2 from the official CDN.
import { createClient } from "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm";

const cfg = window.FRIENDVERSE_CONFIG || {};
if (!cfg.SUPABASE_URL || cfg.SUPABASE_URL.includes("YOUR-PROJECT") ||
    !cfg.SUPABASE_ANON_KEY || cfg.SUPABASE_ANON_KEY.startsWith("YOUR_")) {
  console.info("FriendVerse: add your Supabase URL and publishable key in config.js.");
} else {
  exportClient(createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY));
}

function exportClient(client) {
  window.friendverseSupabase = client;
  window.dispatchEvent(new CustomEvent("friendverse:backend-ready"));
}

// Example calls from your UI:
// await window.friendverseSupabase.auth.signUp({ email, password });
// await window.friendverseSupabase.auth.signInWithPassword({ email, password });
// await window.friendverseSupabase.auth.signOut();
