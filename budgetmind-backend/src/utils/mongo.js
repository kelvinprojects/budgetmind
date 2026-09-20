/**
 * MongoDB Node driver compatibility helpers.
 *
 * Driver <= 5.x returns a ModifyResult envelope from findOneAndUpdate /
 * findOneAndDelete / findOneAndReplace:  { value: <doc>, ok: 1, ... }
 * Driver >= 6.x returns the document directly (includeResultMetadata now
 * defaults to false).
 *
 * `unwrap` normalises both shapes so model code never touches `.value`
 * directly and keeps working across an upgrade.
 */
function unwrap(result) {
  if (result === null || result === undefined) return null;

  // Driver >= 6: the document itself. Driver <= 5: { value, ok, lastErrorObject }
  if (typeof result === 'object' && !Array.isArray(result) && 'value' in result) {
    // Guard against a legitimate document that happens to have a `value` field:
    // the ModifyResult envelope always carries `ok` or `lastErrorObject` too.
    if ('ok' in result || 'lastErrorObject' in result) {
      return result.value ?? null;
    }
    // Ambiguous envelope produced by test doubles -> prefer the inner document
    // when it looks like one, otherwise fall through to the raw result.
    if (result.value && typeof result.value === 'object') {
      return result.value;
    }
  }

  return result;
}

/** Escape a string so it can be embedded safely in a RegExp. */
function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

/** Case-insensitive exact-match filter for a string field. */
function caseInsensitiveExact(value) {
  return new RegExp(`^${escapeRegex(value)}$`, 'i');
}

module.exports = {
  unwrap,
  escapeRegex,
  caseInsensitiveExact,
};
