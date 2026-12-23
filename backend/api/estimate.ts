import { createEstimateHandler, defaultDeps } from '../src/handler.js';

// Vercel answers 405 for every method that is not exported.
export const POST = createEstimateHandler(defaultDeps());
