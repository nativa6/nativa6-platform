import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

async function createLiveKitToken(
  apiKey: string,
  apiSecret: string,
  identity: string,
  roomName: string,
  canPublish: boolean,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(new TextEncoder().encode(JSON.stringify({
    alg: "HS256",
    typ: "JWT",
  })));
  const payload = base64Url(new TextEncoder().encode(JSON.stringify({
    iss: apiKey,
    sub: identity,
    nbf: now - 5,
    iat: now,
    exp: now + 600,
    video: {
      roomJoin: true,
      room: roomName,
      canPublish,
      canSubscribe: true,
      canPublishData: true,
    },
  })));
  const unsignedToken = header + "." + payload;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(apiSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(unsignedToken),
  ));
  return unsignedToken + "." + base64Url(signature);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Método não permitido." }, 405);
  }

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return jsonResponse({ error: "Sessão não autenticada." }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const livekitUrl = Deno.env.get("LIVEKIT_URL");
  const livekitApiKey = Deno.env.get("LIVEKIT_API_KEY");
  const livekitApiSecret = Deno.env.get("LIVEKIT_API_SECRET");

  if (!supabaseUrl || !supabaseAnonKey) {
    return jsonResponse({ error: "Configuração do Supabase incompleta." }, 500);
  }
  if (!livekitUrl || !livekitApiKey || !livekitApiSecret) {
    return jsonResponse({
      error: "O provedor de áudio ainda não foi configurado no servidor.",
      code: "LIVEKIT_NOT_CONFIGURED",
    }, 503);
  }

  try {
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: userData, error: userError } = await supabase.auth.getUser();
    const user = userData.user;
    if (userError || !user) {
      return jsonResponse({ error: "Sessão inválida ou expirada." }, 401);
    }

    const { data: profile, error: profileError } = await supabase
      .from("profiles")
      .select("is_active")
      .eq("id", user.id)
      .maybeSingle();
    if (profileError) {
      return jsonResponse({ error: "Não foi possível validar o estado da conta." }, 500);
    }
    if (profile?.is_active !== true) {
      return jsonResponse({ error: "Esta conta está suspensa." }, 403);
    }

    const body = await req.json().catch(() => ({}));
    const roomId = typeof body.room_id === "string" ? body.room_id : "";
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(roomId)) {
      return jsonResponse({ error: "Identificador da sala inválido." }, 400);
    }

    const { data: membership, error: membershipError } = await supabase
      .from("room_members")
      .select("role,left_at,is_silenced")
      .eq("room_id", roomId)
      .eq("user_id", user.id)
      .is("left_at", null)
      .maybeSingle();

    if (membershipError) {
      return jsonResponse({ error: "Não foi possível validar sua participação na sala." }, 500);
    }
    if (!membership) {
      return jsonResponse({ error: "Entre na sala antes de solicitar o áudio." }, 403);
    }

    const roomName = "nativa6-" + roomId;
    const participantIdentity = "u_" + user.id;
    const participantToken = await createLiveKitToken(
      livekitApiKey,
      livekitApiSecret,
      participantIdentity,
      roomName,
      membership.is_silenced !== true,
    );

    return jsonResponse({
      server_url: livekitUrl,
      participant_token: participantToken,
      room_name: roomName,
      can_publish: membership.is_silenced !== true,
    });
  } catch (error) {
    console.error("livekit-token error:", error);
    return jsonResponse({ error: "Falha interna ao preparar a conexão de voz." }, 500);
  }
});
