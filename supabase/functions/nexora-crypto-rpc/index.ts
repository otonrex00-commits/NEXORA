import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const chains: Record<string, { url: (key: string) => string; family: "evm" | "solana"; chainId?: string }> = {
  ethereum: { family: "evm", chainId: "0x1", url: (key) => `https://eth-mainnet.g.alchemy.com/v2/${key}` },
  base: { family: "evm", chainId: "0x2105", url: (key) => `https://base-mainnet.g.alchemy.com/v2/${key}` },
  polygon: { family: "evm", chainId: "0x89", url: (key) => `https://polygon-mainnet.g.alchemy.com/v2/${key}` },
  bsc: { family: "evm", chainId: "0x38", url: (key) => `https://bnb-mainnet.g.alchemy.com/v2/${key}` },
  solana: { family: "solana", url: (key) => `https://solana-mainnet.g.alchemy.com/v2/${key}` },
};

const evmReadMethods = new Set([
  "eth_chainId", "eth_blockNumber", "eth_getBalance", "eth_getCode",
  "eth_getTransactionByHash", "eth_getTransactionReceipt", "eth_getBlockByNumber",
  "eth_getBlockByHash", "eth_call", "eth_getLogs", "eth_gasPrice",
  "eth_feeHistory", "eth_maxPriorityFeePerGas", "eth_estimateGas",
  "net_version", "web3_clientVersion",
]);
const solanaReadMethods = new Set([
  "getBalance", "getBlock", "getBlockHeight", "getBlockTime", "getEpochInfo",
  "getLatestBlockhash", "getAccountInfo", "getMultipleAccounts",
  "getSignatureStatuses", "getSignaturesForAddress", "getTransaction",
  "getTokenAccountsByOwner", "getTokenAccountBalance", "getTokenSupply",
  "getMinimumBalanceForRentExemption", "getFeeForMessage", "getSlot",
  "getVersion", "getHealth", "getRecentPrioritizationFees",
]);

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) return json({ error: "Backend authentication is not configured" }, 503);

  const authClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error: authError } = await authClient.auth.getUser();
  if (authError || !user) return json({ error: "Invalid or expired session" }, 401);

  const apiKey = Deno.env.get("ALCHEMY_API_KEY");
  if (!apiKey) return json({ error: "Blockchain RPC provider is not configured" }, 503);

  const length = Number(req.headers.get("content-length") || "0");
  if (length > 32_768) return json({ error: "Request too large" }, 413);

  let body: { chain?: string; method?: string; params?: unknown[]; id?: string | number };
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }
  const chainKey = String(body.chain || "").toLowerCase();
  const method = String(body.method || "");
  const chain = chains[chainKey];
  if (!chain) return json({ error: "Unsupported chain" }, 400);
  if (!Array.isArray(body.params) || body.params.length > 10) {
    return json({ error: "params must be an array with at most 10 items" }, 400);
  }
  const allowed = chain.family === "evm" ? evmReadMethods : solanaReadMethods;
  if (!allowed.has(method)) return json({ error: "RPC method is not permitted by this read-only gateway" }, 403);

  if (chain.family === "evm" && method === "eth_getLogs") {
    const filter = body.params[0] as Record<string, unknown> | undefined;
    if (filter && typeof filter === "object" && filter.fromBlock && filter.toBlock) {
      const from = Number.parseInt(String(filter.fromBlock), 16);
      const to = Number.parseInt(String(filter.toBlock), 16);
      if (Number.isFinite(from) && Number.isFinite(to) && to - from > 2_000) {
        return json({ error: "Log queries are limited to 2,000 blocks per request" }, 400);
      }
    }
  }

  const upstreamBody = {
    jsonrpc: "2.0",
    id: body.id ?? "nexora",
    method,
    params: body.params,
  };

  try {
    const upstream = await fetch(chain.url(apiKey), {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(upstreamBody),
      signal: AbortSignal.timeout(15_000),
    });
    const text = await upstream.text();
    return new Response(text, {
      status: upstream.status,
      headers: corsHeaders,
    });
  } catch {
    return json({ error: "Blockchain provider request failed" }, 502);
  }
});
