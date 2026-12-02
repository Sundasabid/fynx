// Shared CORS headers for every Fynx Edge Function. The Flutter web build
// calls these cross-origin (its own localhost/production origin vs.
// *.functions.supabase.co), so every response — including the OPTIONS
// preflight — needs these. Wildcard origin is fine here: these endpoints
// take a bearer token in a header, never a cookie, so there's no ambient
// credential for a third-party page to ride on via CORS.
export const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function handleCorsPreflight(req: Request): Response | null {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  return null;
}

export function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
