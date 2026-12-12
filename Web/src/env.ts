export interface Env {
  DB: D1Database;
  APP_STORE_URL?: string;
}

export const LIMITS = {
  maxPollCiphertextChars: 16_384,
  maxResponseCiphertextChars: 4_096,
  maxResponsesPerPoll: 100,
  minTtlSeconds: 60 * 60,
  maxTtlSeconds: 90 * 24 * 60 * 60,
  defaultTtlSeconds: 14 * 24 * 60 * 60,
  pollIdLength: 12,
} as const;

export const DEFAULT_APP_STORE_URL = "https://apps.apple.com/search?term=Atelier+Folio";
