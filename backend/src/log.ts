export interface LogEvent {
  outcome: 'ok' | 'not_food' | 'error';
  code?: string;
  /** Which limit refused the scan; tells a store outage from the spend cap. */
  limit?: 'day' | 'month' | 'ip' | 'spend' | 'store';
  /** The refund or settle call failed, so the counters are now too high. */
  settleFailed?: true;
  ms: number;
  bytes: number;
  model?: string;
  promptTokens?: number;
  outputTokens?: number;
  thoughtsTokens?: number;
}

export type Logger = (event: LogEvent) => void;

/**
 * One JSON line per call. The type above is the whole allow-list: never add
 * the image, base64, headers, query, IP, item names or model text, and never
 * log a caught error's message or stack (only a code).
 */
export const logEvent: Logger = (event) => {
  console.log(JSON.stringify(event));
};
