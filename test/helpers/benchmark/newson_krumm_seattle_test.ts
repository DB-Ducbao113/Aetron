import {
  orderedSharedMeters,
  seattleBoundaryNodeAliases,
} from "./newson_krumm_seattle.ts";

Deno.test("ordered overlap respects direction, repeats and traversal order", () => {
  const length = (edge: string) => edge.startsWith("long") ? 10 : 1;
  const reference = ["long:1", "short:1", "long:1"];
  const matched = ["short:1", "long:1", "long:1", "long:0"];
  const common = orderedSharedMeters(reference, matched, length);
  if (common !== 20) {
    throw new Error(`Expected ordered overlap of 20 m, got ${common}`);
  }
});

Deno.test("joins only unambiguous coincident endpoints from separate Seattle tiles", () => {
  const split = { lat: 47, lng: -122 };
  const sameTile = { lat: 47, lng: -123 };
  const ambiguous = { lat: 48, lng: -122 };
  const aliases = seattleBoundaryNodeAliases(
    new Map([
      ["884148400033", split],
      ["884147801204", split],
      ["884148400011", sameTile],
      ["884148400012", sameTile],
      ["884148400013", ambiguous],
      ["884147800014", ambiguous],
      ["884147800015", ambiguous],
      ["884147800016", { lat: 47, lng: -122.0000001 }],
    ]),
  );
  if (
    aliases.size !== 1 || aliases.get("884148400033") !== "884147801204"
  ) {
    throw new Error(`Unexpected node aliases: ${JSON.stringify([...aliases])}`);
  }
});
