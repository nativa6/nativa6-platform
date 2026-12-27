import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { RoomServiceClient } from "npm:livekit-server-sdk@2.21.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function response(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return response({ error: "Método não permitido." }, 405);

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return response({ error: "Sessão não autenticada." }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const livekitUrl = Deno.env.get("LIVEKIT_URL");
  const livekitApiKey = Deno.env.get("LIVEKIT_API_KEY");
  const livekitApiSecret = Deno.env.get("LIVEKIT_API_SECRET");
  if (!supabaseUrl || !supabaseAnonKey) return response({ error: "Configuração do Supabase incompleta." }, 500);
  if (!livekitUrl || !livekitApiKey || !livekitApiSecret) return response({ error: "LiveKit não configurado no servidor." }, 503);

  try {
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await supabase.auth.getUser();
    if (userError || !userData.user) return response({ error: "Sessão inválida ou expirada." }, 401);

    const body = await req.json().catch(() => ({}));
    const roomId = typeof body.room_id === "string" ? body.room_id : "";
    const targetUserId = typeof body.target_user_id === "string" ? body.target_user_id : "";
    const action = typeof body.action === "string" ? body.action : "";
    if (!/^[0-9a-f-]{36}$/i.test(roomId) || !/^[0-9a-f-]{36}$/i.test(targetUserId)) {
      return response({ error: "Identificador inválido." }, 400);
    }
    if (!["promote_admin", "demote_admin", "silence", "unsilence", "remove"].includes(action)) {
      return response({ error: "Ação inválida." }, 400);
    }

    const { error: moderationError } = await supabase.rpc("manage_room_member", {
      p_room_id: roomId,
      p_target_user_id: targetUserId,
      p_action: action,
    });
    if (moderationError) return response({ error: moderationError.message }, 403);

    if (["silence", "unsilence", "remove"].includes(action)) {
      const host = livekitUrl.replace(/^wss:/, "https:").replace(/^ws:/, "http:");
      const service = new RoomServiceClient(host, livekitApiKey, livekitApiSecret);
      const roomName = "nativa6-" + roomId;
      const identity = "u_" + targetUserId;
      try {
        if (action === "silence") {
          await service.updateParticipant(roomName, identity, { permission: { canPublish: false } });
        } else if (action === "unsilence") {
          await service.updateParticipant(roomName, identity, { permission: { canPublish: true } });
        } else {
          await service.removeParticipant(roomName, identity);
        }
      } catch (livekitError) {
        // Database membership and future token permissions remain authoritative if
        // the participant is not currently connected to LiveKit.
        console.warn("LiveKit moderation update skipped:", livekitError);
      }
    }

    return response({ success: true });
  } catch (error) {
    console.error("room-moderation error:", error);
    return response({ error: "Falha interna ao aplicar a moderação." }, 500);
  }
});
