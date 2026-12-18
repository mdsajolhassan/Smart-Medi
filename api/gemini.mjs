import crypto from 'node:crypto';

const PROJECT_ID = 'smart-medi-b25ef';
const ALLOWED_MODELS = [
  'gemini-3.5-flash',
  'gemini-3.1-flash-lite',
  'gemini-flash-lite-latest',
  'gemini-flash-latest',
];
const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
  'application/pdf',
]);
const CERT_ENDPOINT =
  'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';
const ALLOWED_ORIGINS = new Set([
  'https://smart-medi-xi.vercel.app',
  'https://smart-medi-b25ef.web.app',
  'https://smart-medi-b25ef.firebaseapp.com',
]);

let cachedCerts = null;
let certsExpiresAt = 0;

function corsHeaders(request) {
  const origin = request?.headers?.get('origin') || '';
  const allowOrigin = ALLOWED_ORIGINS.has(origin)
    ? origin
    : 'https://smart-medi-xi.vercel.app';
  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Vary': 'Origin',
  };
}

function jsonResponse(body, status = 200, request = null) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      ...corsHeaders(request),
    },
  });
}

export async function OPTIONS(request) {
  return new Response(null, {
    status: 204,
    headers: {
      ...corsHeaders(request),
      'Cache-Control': 'no-store',
    },
  });
}

function base64UrlDecode(segment) {
  const padded = segment.replace(/-/g, '+').replace(/_/g, '/');
  const padLen = (4 - (padded.length % 4)) % 4;
  return Buffer.from(padded + '='.repeat(padLen), 'base64');
}

async function getFirebasePublicCerts() {
  const now = Date.now();
  if (cachedCerts && now < certsExpiresAt) {
    return cachedCerts;
  }

  const resp = await fetch(CERT_ENDPOINT);
  if (!resp.ok) {
    throw new Error(`Unable to fetch Firebase verification certificates (${resp.status})`);
  }
  const cacheControl = resp.headers.get('cache-control') || '';
  const maxAgeMatch = /max-age=(\d+)/i.exec(cacheControl);
  const maxAgeMs = maxAgeMatch ? Number(maxAgeMatch[1]) * 1000 : 3600 * 1000;
  cachedCerts = await resp.json();
  certsExpiresAt = now + maxAgeMs;
  return cachedCerts;
}

async function verifyFirebaseIdToken(idToken) {
  const parts = idToken.split('.');
  if (parts.length !== 3) {
    throw new Error('Malformed bearer token.');
  }

  const [headerB64, payloadB64, signatureB64] = parts;
  const header = JSON.parse(base64UrlDecode(headerB64).toString('utf8'));
  const payload = JSON.parse(base64UrlDecode(payloadB64).toString('utf8'));

  if (header.alg !== 'RS256' || typeof header.kid !== 'string' || !header.kid) {
    throw new Error('Unsupported token algorithm or missing key ID.');
  }

  const certs = await getFirebasePublicCerts();
  const certPem = certs[header.kid];
  if (!certPem) {
    throw new Error('Signing certificate not found.');
  }

  const verifier = crypto.createVerify('RSA-SHA256');
  verifier.update(`${headerB64}.${payloadB64}`);
  verifier.end();
  const signatureValid = verifier.verify(certPem, base64UrlDecode(signatureB64));
  if (!signatureValid) {
    throw new Error('Invalid token signature.');
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (payload.aud !== PROJECT_ID) {
    throw new Error('Invalid token audience.');
  }
  if (payload.iss !== `https://securetoken.google.com/${PROJECT_ID}`) {
    throw new Error('Invalid token issuer.');
  }
  if (typeof payload.sub !== 'string' || !payload.sub) {
    throw new Error('Missing token subject.');
  }
  if (typeof payload.exp !== 'number' || payload.exp <= nowSec) {
    throw new Error('Expired token.');
  }
  if (typeof payload.iat !== 'number' || payload.iat > nowSec + 300) {
    throw new Error('Invalid token issued-at timestamp.');
  }
  if (payload.email_verified !== true) {
    throw new Error('Verified email required to access AI services.');
  }

  return payload;
}

function resolveServerApiKeys() {
  const keys = [];
  for (let i = 1; i <= 5; i++) {
    const val = process.env[`GEMINI_API_KEY_${i}`];
    if (val && val.trim() && !keys.includes(val.trim())) {
      keys.push(val.trim());
    }
  }
  if (process.env.GEMINI_API_KEY && process.env.GEMINI_API_KEY.trim()) {
    const k = process.env.GEMINI_API_KEY.trim();
    if (!keys.includes(k)) keys.push(k);
  }
  if (process.env.GEMINI_API_KEYS && process.env.GEMINI_API_KEYS.trim()) {
    for (const raw of process.env.GEMINI_API_KEYS.split(',')) {
      const k = raw.trim();
      if (k && !keys.includes(k)) keys.push(k);
    }
  }
  return keys;
}

export async function POST(request) {
  try {
    const authHeader = request.headers.get('authorization') || '';
    if (!authHeader.startsWith('Bearer ')) {
      return jsonResponse({ error: 'Authentication required.' }, 401, request);
    }
    const idToken = authHeader.slice(7).trim();
    if (!idToken) {
      return jsonResponse({ error: 'Empty authorization token.' }, 401, request);
    }

    try {
      await verifyFirebaseIdToken(idToken);
    } catch (authErr) {
      console.error('[api/gemini] Auth verification failed:', authErr.message);
      return jsonResponse({ error: 'Unauthorized session. Please sign in again.' }, 401, request);
    }

    const keys = resolveServerApiKeys();
    if (keys.length === 0) {
      console.error('[api/gemini] No server-side GEMINI_API_KEY* environment variables configured.');
      return jsonResponse({ error: 'AI service is not configured on the server.' }, 503, request);
    }

    let reqBody;
    try {
      reqBody = await request.json();
    } catch {
      return jsonResponse({ error: 'Invalid JSON request body.' }, 400, request);
    }

    const { mimeType, base64Data, systemPrompt, model: requestedModel } = reqBody || {};
    if (
      typeof mimeType !== 'string' ||
      !ALLOWED_MIME_TYPES.has(mimeType) ||
      typeof base64Data !== 'string' ||
      base64Data.length === 0 ||
      base64Data.length > 5_500_000 ||
      typeof systemPrompt !== 'string' ||
      systemPrompt.trim().length === 0
    ) {
      return jsonResponse({ error: 'Invalid document payload or unsupported file type.' }, 400, request);
    }

    const modelsToTry =
      typeof requestedModel === 'string' && ALLOWED_MODELS.includes(requestedModel)
        ? [requestedModel, ...ALLOWED_MODELS.filter((m) => m !== requestedModel)]
        : ALLOWED_MODELS;

    const payload = {
      contents: [
        {
          parts: [
            { text: systemPrompt },
            {
              inlineData: {
                mimeType,
                data: base64Data,
              },
            },
          ],
        },
      ],
      generationConfig: {
        responseMimeType: 'application/json',
        temperature: 0,
      },
    };

    const deadKeys = new Set();
    let lastStatus = 503;

    for (const model of modelsToTry) {
      for (const apiKey of keys) {
        if (deadKeys.has(apiKey)) continue;

        const controller = new AbortController();
        // Bound each model attempt (primary models that hang rotate promptly to fast fallbacks)
        const timeoutMs = model === 'gemini-3.5-flash' ? 14000 : 22000;
        const timer = setTimeout(() => controller.abort(), timeoutMs);

        try {
          const upstream = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
            {
              method: 'POST',
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey,
              },
              body: JSON.stringify(payload),
              signal: controller.signal,
            },
          );
          clearTimeout(timer);

          const text = await upstream.text();
          lastStatus = upstream.status;

          if (upstream.ok) {
            return new Response(text, {
              status: 200,
              headers: {
                'Content-Type': 'application/json; charset=utf-8',
                'Cache-Control': 'no-store',
                'X-SmartMedi-Model': model,
                ...corsHeaders(request),
              },
            });
          }

          console.error(`[api/gemini] Upstream HTTP ${upstream.status} on model=${model}`);
          if (upstream.status === 400 || upstream.status === 401 || upstream.status === 403) {
            deadKeys.add(apiKey);
            continue;
          }
          if (upstream.status === 404) {
            break; // Try next model
          }
          // 429 / 5xx -> rotate to next key or model
        } catch (err) {
          clearTimeout(timer);
          console.error(`[api/gemini] Upstream error on model=${model}:`, err.name || err.message);
          lastStatus = err.name === 'AbortError' ? 504 : 503;
        }
      }
    }

    return jsonResponse(
      { error: 'AI service is temporarily unavailable across configured models.' },
      lastStatus === 429 ? 429 : 503,
      request,
    );
  } catch (err) {
    console.error('[api/gemini] Unexpected server failure:', err);
    return jsonResponse({ error: 'Internal AI proxy error.' }, 500, request);
  }
}
