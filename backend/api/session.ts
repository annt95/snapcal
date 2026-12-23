import { createSessionHandler, defaultSessionDeps } from '../src/sessionHandler.js';

// Vercel answers 405 for every method that is not exported.
export const POST = createSessionHandler(defaultSessionDeps());
