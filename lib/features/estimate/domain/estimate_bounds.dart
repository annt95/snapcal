/// Numeric limits for one estimate response. The proxy checks the same limits
/// in `backend/src/validate.ts` (TypeScript and Dart cannot share code); both
/// copies are tested against the fixtures in `contract/estimate/`.
library;

/// The only wire version this app understands.
const int kWireVersion = 1;

/// Items in one meal (the contract allows 1-12).
const int kMaxItems = 12;

/// Longest item name kept, in characters; longer names are cut.
const int kMaxNameLength = 80;

/// Largest believable grams value for one item.
const double kMaxGramsPerItem = 3000;

/// Largest believable kcal value for one item.
const double kMaxKcalPerItem = 5000;

/// Largest believable protein, carbs or fat value for one item, in grams.
const double kMaxMacroGramsPerItem = 500;
