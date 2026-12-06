# NEXORA Rex AI Worker

This directory contains the source for the deployed `nexora-rex-ai` Cloudflare Worker.

## Required Cloudflare bindings

- **AI service binding:** `AI`
- **Plain-text variable:** `SUPABASE_URL`
- **Plain-text variable:** `SUPABASE_PUBLISHABLE_KEY`

The Worker validates the caller's Supabase access token before invoking Workers AI. It does not require a Supabase service-role key.

## Model

Uses `@cf/zai-org/glm-4.7-flash` through the Workers AI binding.

## Deploy

From this directory, use Wrangler after authenticating to the intended Cloudflare account:

```sh
wrangler deploy
```

Do not commit `.dev.vars`, access tokens, or any private credentials.
