const num = { type: 'number', minimum: 0 } as const;

// Gemini ignores some keywords (e.g. maxLength), so validate.ts re-checks
// every bound; this schema only steers the model.
export const MODEL_RESPONSE_SCHEMA = {
  type: 'object',
  properties: {
    is_food: { type: 'boolean' },
    confidence: { type: 'string', enum: ['low', 'medium', 'high'] },
    items: {
      type: 'array',
      maxItems: 12,
      items: {
        type: 'object',
        properties: {
          name: { type: 'string', maxLength: 80 },
          grams_low: num,
          grams_high: num,
          kcal_low: num,
          kcal_high: num,
          protein_low: num,
          protein_high: num,
          carbs_low: num,
          carbs_high: num,
          fat_low: num,
          fat_high: num,
        },
        required: [
          'name',
          'grams_low',
          'grams_high',
          'kcal_low',
          'kcal_high',
          'protein_low',
          'protein_high',
          'carbs_low',
          'carbs_high',
          'fat_low',
          'fat_high',
        ],
      },
    },
  },
  required: ['is_food', 'confidence', 'items'],
} as const;
