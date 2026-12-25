export class AdaptiveCanonicalInvalid extends Error {
  readonly code = "ADAPTIVE_CANONICAL_INVALID";

  constructor() {
    super("ADAPTIVE_CANONICAL_INVALID");
    this.name = "AdaptiveCanonicalInvalid";
  }
}
