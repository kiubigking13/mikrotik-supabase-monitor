// Deploy as an Edge Function named: mikrotik-monitor
// IMPORTANT: set Verify JWT = OFF for this function.
// This function authenticates MikroTik using the project secret MIKROTIK_DEVICE_TOKEN.
// One Supabase project is intended for one MikroTik device in this portable kit.

import { createClient } from "npm:@supabase/supabase-js@2";

const ALLOWED_INTERVALS = [60, 120, 300, 600, 900, 1800];
const DEVICE_TOKEN_HEADER = "x-device-token";

function jsonResponse(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

function constantTimeEqual(a: string, b: string): boolean {
  const left = new TextEncoder().encode(a);
  const right = new TextEncoder().encode(b);
  let diff = left.length ^ right.length;
  const max = Math.max(left.length, right.length);
  for (let i = 0; i < max; i++) {
    diff |= (left[i] ?? 0) ^ (right[i] ?? 0);
  }
  return diff === 0;
}

function getServerSecretKey(): string | null {
  // Current Supabase projects expose named secret API keys as a JSON dictionary.
  const keysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (keysRaw) {
    try {
      const keys = JSON.parse(keysRaw) as Record<string, string>;
      if (keys.default) return keys.default;
    } catch (error) {
      console.error("Could not parse SUPABASE_SECRET_KEYS");
    }
  }

  // Backward compatibility for projects exposing the legacy environment variable.
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? null;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204 });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const expectedToken = Deno.env.get("MIKROTIK_DEVICE_TOKEN") ?? "";
  const receivedToken = req.headers.get(DEVICE_TOKEN_HEADER) ?? "";

  if (expectedToken.length < 64) {
    console.error("MIKROTIK_DEVICE_TOKEN is missing or shorter than 64 characters");
    return jsonResponse({ error: "Server configuration error" }, 500);
  }

  if (!constantTimeEqual(expectedToken, receivedToken)) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  let body: {
    device_name?: unknown;
    event_type?: unknown;
    heartbeat_interval_seconds?: unknown;
  };

  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const deviceName = typeof body.device_name === "string" ? body.device_name : "";
  if (!/^[A-Za-z0-9._-]{1,63}$/.test(deviceName)) {
    return jsonResponse({ error: "Invalid device_name" }, 400);
  }

  const eventType = typeof body.event_type === "string" ? body.event_type : "";
  const allowedEvents = ["test", "boot", "heartbeat", "config_poll", "config_applied"];
  if (!allowedEvents.includes(eventType)) {
    return jsonResponse({ error: "Invalid event_type" }, 400);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serverKey = getServerSecretKey();
  if (!supabaseUrl || !serverKey) {
    console.error("Supabase URL or server secret key is unavailable");
    return jsonResponse({ error: "Server configuration error" }, 500);
  }

  const supabase = createClient(supabaseUrl, serverKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: router, error: routerError } = await supabase
    .from("routers")
    .select(
      "id, device_name, is_online, last_seen_at, monitoring_mode, heartbeat_interval_seconds, applied_heartbeat_interval_seconds",
    )
    .eq("device_name", deviceName)
    .maybeSingle();

  if (routerError) {
    console.error("Router lookup failed:", routerError.message);
    return jsonResponse({ error: "Database lookup failed" }, 500);
  }

  if (!router) {
    return jsonResponse({ error: "Router not registered" }, 404);
  }

  if (eventType === "test") {
    return jsonResponse({
      ok: true,
      test: true,
      device_name: router.device_name,
      database: "connected",
    });
  }

  if (eventType === "config_poll") {
    const now = new Date().toISOString();
    const { error } = await supabase
      .from("routers")
      .update({ last_control_seen_at: now })
      .eq("id", router.id);

    if (error) {
      console.error("Config poll timestamp update failed:", error.message);
      return jsonResponse({ error: "Config poll update failed" }, 500);
    }

    return jsonResponse({
      ok: true,
      event_type: "config_poll",
      monitoring_mode: router.monitoring_mode,
      heartbeat_interval_seconds: router.heartbeat_interval_seconds,
      applied_heartbeat_interval_seconds: router.applied_heartbeat_interval_seconds ?? 0,
    });
  }

  if (eventType === "config_applied") {
    const appliedSeconds = Number(body.heartbeat_interval_seconds);
    if (!ALLOWED_INTERVALS.includes(appliedSeconds)) {
      return jsonResponse({ error: "Invalid heartbeat interval" }, 400);
    }

    if (appliedSeconds !== router.heartbeat_interval_seconds) {
      return jsonResponse({
        error: "Configuration changed before acknowledgement",
        current_heartbeat_interval_seconds: router.heartbeat_interval_seconds,
      }, 409);
    }

    const now = new Date().toISOString();
    const { data: acknowledgedRow, error } = await supabase
      .from("routers")
      .update({
        applied_heartbeat_interval_seconds: appliedSeconds,
        last_config_applied_at: now,
      })
      .eq("id", router.id)
      .eq("heartbeat_interval_seconds", appliedSeconds)
      .select("id")
      .maybeSingle();

    if (error) {
      console.error("Config acknowledgement failed:", error.message);
      return jsonResponse({ error: "Config acknowledgement failed" }, 500);
    }
    if (!acknowledgedRow) {
      return jsonResponse({
        error: "Configuration changed before acknowledgement",
      }, 409);
    }

    return jsonResponse({
      ok: true,
      event_type: "config_applied",
      device_name: deviceName,
      heartbeat_interval_seconds: appliedSeconds,
    });
  }

  // Presence state and transition event are written atomically in PostgreSQL.
  const { data: presenceResult, error: presenceError } = await supabase.rpc(
    "record_router_presence",
    {
      p_device_name: deviceName,
      p_event_type: eventType,
    },
  );

  if (presenceError) {
    console.error("Presence update failed:", presenceError.message);
    return jsonResponse({ error: "Presence update failed" }, 500);
  }

  return jsonResponse(presenceResult ?? { ok: true });
});
