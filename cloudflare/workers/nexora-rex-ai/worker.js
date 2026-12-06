const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Authorization, Content-Type",
  "Cache-Control": "no-store",
};
const json = (data, status = 200) => new Response(JSON.stringify(data), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") return new Response(null, { headers: cors });
    if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);
    const authorization = request.headers.get("Authorization") || "";
    if (!authorization.startsWith("Bearer ")) return json({ error: "Sign in to use Rex." }, 401);

    const authCheck = await fetch(env.SUPABASE_URL + "/auth/v1/user", {
      headers: { apikey: env.SUPABASE_PUBLISHABLE_KEY, Authorization: authorization },
    });
    if (!authCheck.ok) return json({ error: "Your NEXORA session is invalid. Sign in again." }, 401);

    let payload;
    try { payload = await request.json(); }
    catch { return json({ error: "Send a valid chat message." }, 400); }

    const raw = Array.isArray(payload.messages) ? payload.messages : [{ role: "user", content: payload.message }];
    const messages = raw
      .filter((m) => m && ["user", "assistant"].includes(m.role) && typeof m.content === "string")
      .slice(-20)
      .map((m) => ({ role: m.role, content: m.content.slice(0, 8000) }));
    if (!messages.length || !messages.some((m) => m.role === "user")) {
      return json({ error: "Enter a message for Rex." }, 400);
    }

    try {
      const result = await env.AI.run("@cf/zai-org/glm-4.7-flash", {
        messages: [
          {
            role: "system",
            content: "You are Rex, NEXORA's general-purpose AI assistant. You are not limited to NEXORA support. Answer questions across education, science, technology, writing, reasoning, everyday life, and general knowledge. Be clear, useful, accurate, and appropriately concise. Explain uncertainty rather than guessing. Do not claim to have checked live news, current prices, or real-time facts unless a verified live search tool is provided. For high-stakes medical, legal, and financial questions, give general information and encourage qualified professional advice. Never request passwords, authentication codes, or payment secrets.",
          },
          ...messages,
        ],
        max_completion_tokens: 1200,
      chat_template_kwargs: { enable_thinking: false },
        temperature: 0.55,
      });
      const reply = typeof result === "string"
        ? result
        : result?.choices?.[0]?.message?.content
          ?? result?.response
          ?? result?.output_text
          ?? result?.result?.response;
      if (typeof reply !== "string" || !reply.trim()) {
        return json({ error: "Rex could not produce a reply. Try again." }, 502);
      }
      return json({ reply: reply.trim() });
    } catch (error) {
      return json({ error: "Rex is temporarily unavailable. Please try again shortly." }, 502);
    }
  },
};