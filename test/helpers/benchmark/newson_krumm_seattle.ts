// Local replay of Newson & Krumm (2009), Sections 3–6, on their Seattle files.
// Run: deno run --allow-read test/helpers/benchmark/newson_krumm_seattle.ts DATA_DIR
import {
  type GeoPoint,
  haversineMeters,
  logEmissionProb,
  logTransitionProb,
  projectPointToSegment,
} from "../../../backend/supabase/functions/route-correction-worker/hmm_map_matcher.ts";

type Edge = {
  id: string;
  from: string;
  to: string;
  twoWay: boolean;
  speed: number;
  points: GeoPoint[];
  offsets: number[];
  meters: number;
};
type Obs = GeoPoint & { seconds: number };
type Travel = { meters: number; seconds: number; edges: string[] };
type Arc = { edge: Edge; to: string; forward: boolean };
type Candidate = { edge: Edge; offset: number; error: number };
type Stage = {
  obs: Obs;
  candidates: Candidate[];
  scores: number[];
  prev: (null | { i: number; route: string[] })[];
};

// Paper §4 and §5.2. The per-observation manual matches needed for Eq. 6
// are unavailable. Compare the existing Aetron parameter with Fig. 5.
const sigma = 4.07;
const aetronBeta = 6.0;
// Fit ln(y) against x over the first 16 vector points of the dotted curve.
// This reads the drawn fit, not the author's per-interval Eq. 6 estimates.
const figure5Beta = 0.1544;
const radius = 200;
const cellSize = 0.004;
function cell(value: number) {
  return Math.floor(value / cellSize);
}
function directed(edge: Edge, forward: boolean): string {
  return `${edge.id}:${forward ? 1 : 0}`;
}

function rows(path: string): string[][] {
  return Deno.readTextFileSync(path).trimEnd().split(/\r?\n/)
    .slice(1).map((row) => row.split("\t"));
}

export function seattleBoundaryNodeAliases(
  nodes: ReadonlyMap<string, GeoPoint>,
): Map<string, string> {
  const byCoordinate = new Map<string, string[]>();
  for (const [id, p] of nodes) {
    const key = `${p.lng},${p.lat}`;
    const ids = byCoordinate.get(key);
    if (ids) ids.push(id);
    else byCoordinate.set(key, [id]);
  }
  const aliases = new Map<string, string>();
  for (const ids of byCoordinate.values()) {
    // Seattle's exported IDs are tile prefix + local node number. Two
    // endpoints with different tile prefixes can be the same road node.
    // Leave coincident nodes in the same tile and ambiguous groups alone.
    if (ids.length !== 2 || ids[0].slice(0, 7) === ids[1].slice(0, 7)) {
      continue;
    }
    const [canonical, alias] = ids.sort();
    aliases.set(alias, canonical);
  }
  return aliases;
}

function readNetwork(path: string) {
  const edges = new Map<string, Edge>();
  const nodes = new Map<string, GeoPoint>();
  const adjacency = new Map<string, Arc[]>();
  const grid = new Map<string, Edge[]>();
  for (const [id, from, to, twoWay, speedText, count, shape] of rows(path)) {
    const points = shape.slice(11, -1).split(",").map((coordinate) => {
      const [lng, lat] = coordinate.trim().split(/\s+/).map(Number);
      return { lat, lng };
    });
    const speed = Number(speedText);
    if (
      !shape.startsWith("LINESTRING(") || points.length !== Number(count) ||
      points.length < 2 || speed <= 0 || !Number.isFinite(speed) ||
      points.some(({ lat, lng }) =>
        !Number.isFinite(lat) || !Number.isFinite(lng)
      )
    ) throw new Error(`Invalid Seattle edge ${id}`);
    const offsets = [0];
    for (let i = 1; i < points.length; i++) {
      offsets.push(offsets[i - 1] + haversineMeters(points[i - 1], points[i]));
    }
    const edge = {
      id,
      from,
      to,
      twoWay: twoWay === "1",
      speed,
      points,
      offsets,
      meters: offsets.at(-1)!,
    };
    edges.set(id, edge);
    for (
      const [node, point] of [[from, points[0]], [to, points.at(-1)!]] as const
    ) {
      const previous = nodes.get(node);
      if (
        previous && (previous.lat !== point.lat || previous.lng !== point.lng)
      ) {
        throw new Error(`Inconsistent Seattle node coordinates: ${node}`);
      }
      nodes.set(node, point);
    }
    const y = points.map((p) => cell(p.lat));
    const x = points.map((p) => cell(p.lng));
    for (let j = Math.min(...y); j <= Math.max(...y); j++) {
      for (let i = Math.min(...x); i <= Math.max(...x); i++) {
        const key = `${i},${j}`;
        if (!grid.has(key)) grid.set(key, []);
        grid.get(key)!.push(edge);
      }
    }
  }
  const aliases = seattleBoundaryNodeAliases(nodes);
  for (const edge of edges.values()) {
    edge.from = aliases.get(edge.from) ?? edge.from;
    edge.to = aliases.get(edge.to) ?? edge.to;
    addArc(edge.from, { edge, to: edge.to, forward: true });
    if (edge.twoWay) addArc(edge.to, { edge, to: edge.from, forward: false });
  }
  return { edges, adjacency, grid, mergedBoundaryNodes: aliases.size };

  function addArc(node: string, arc: Arc) {
    if (!adjacency.has(node)) adjacency.set(node, []);
    adjacency.get(node)!.push(arc);
  }
}

function candidatesFor(obs: Obs, grid: Map<string, Edge[]>): Candidate[] {
  const marginLat = radius / 110000;
  const marginLng = marginLat / Math.cos(obs.lat * Math.PI / 180);
  const seen = new Set<Edge>();
  for (let y = cell(obs.lat - marginLat); y <= cell(obs.lat + marginLat); y++) {
    for (
      let x = cell(obs.lng - marginLng);
      x <= cell(obs.lng + marginLng);
      x++
    ) {
      for (const edge of grid.get(`${x},${y}`) ?? []) seen.add(edge);
    }
  }
  const candidates: Candidate[] = [];
  for (const edge of seen) {
    let error = Infinity;
    let offset = 0;
    for (let k = 1; k < edge.points.length; k++) {
      const p = projectPointToSegment(obs, edge.points[k - 1], edge.points[k]);
      if (p.distM < error) {
        error = p.distM;
        offset = edge.offsets[k - 1] +
          p.fraction * (edge.offsets[k] - edge.offsets[k - 1]);
      }
    }
    if (error <= radius) candidates.push({ edge, offset, error });
  }
  return candidates;
}

function shortestPaths(
  start: string,
  limit: number,
  graph: Map<string, Arc[]>,
) {
  type Path = { meters: number; seconds: number; arc?: Arc; prev?: Path };
  const startPath: Path = { meters: 0, seconds: 0 };
  const best = new Map<string, Path>([[start, startPath]]);
  const frontier = new Set([start]);
  while (frontier.size) {
    let node: string | undefined;
    let distance = Infinity;
    for (const id of frontier) {
      const value = best.get(id)!.meters;
      if (value < distance) {
        node = id;
        distance = value;
      }
    }
    const prev = best.get(node!)!;
    frontier.delete(node!);
    for (const arc of graph.get(node!) ?? []) {
      const meters = distance + arc.edge.meters;
      if (meters > limit || meters >= (best.get(arc.to)?.meters ?? Infinity)) {
        continue;
      }
      best.set(arc.to, {
        meters,
        seconds: prev.seconds + arc.edge.meters / arc.edge.speed,
        prev,
        arc,
      });
      frontier.add(arc.to);
    }
  }
  return best;
}

function advance(
  left: Stage,
  right: Stage,
  graph: Map<string, Arc[]>,
  beta: number,
): boolean {
  const straight = haversineMeters(left.obs, right.obs);
  const dt = right.obs.seconds - left.obs.seconds;
  const limit = Math.min(straight + 2000, 50 * dt);
  const search = new Map<string, ReturnType<typeof shortestPaths>>();
  const exits = left.candidates.map(({ edge, offset }) => [
    { node: edge.to, meters: edge.meters - offset, forward: true },
    ...(edge.twoWay
      ? [{ node: edge.from, meters: offset, forward: false }]
      : []),
  ]);
  for (let j = 0; j < right.candidates.length; j++) {
    const b = right.candidates[j];
    const entries = [
      { node: b.edge.from, meters: b.offset, forward: true },
      ...(b.edge.twoWay
        ? [{
          node: b.edge.to,
          meters: b.edge.meters - b.offset,
          forward: false,
        }]
        : []),
    ];
    let best = -Infinity;
    let back: Stage["prev"][number] = null;
    for (let i = 0; i < left.candidates.length; i++) {
      if (!Number.isFinite(left.scores[i])) continue;
      const a = left.candidates[i];
      let travel: Travel | undefined;
      if (a.edge === b.edge && (b.offset >= a.offset || a.edge.twoWay)) {
        const meters = Math.abs(b.offset - a.offset);
        travel = {
          meters,
          seconds: meters / a.edge.speed,
          edges: meters > 0 ? [directed(a.edge, b.offset > a.offset)] : [],
        };
      }
      for (const exit of exits[i]) {
        if (!search.has(exit.node)) {
          search.set(exit.node, shortestPaths(exit.node, limit, graph));
        }
        for (const entry of entries) {
          const middle = search.get(exit.node)!.get(entry.node);
          if (!middle) continue;
          const meters = exit.meters + middle.meters + entry.meters;
          if (meters >= (travel?.meters ?? Infinity)) continue;
          const seconds = exit.meters / a.edge.speed + middle.seconds +
            entry.meters / b.edge.speed;
          // A projection that lands at a node need not traverse its edge.
          const edges = entry.meters > 0
            ? [directed(b.edge, entry.forward)]
            : [];
          for (let p = middle; p.arc; p = p.prev!) {
            edges.push(directed(p.arc.edge, p.arc.forward));
          }
          if (exit.meters > 0) edges.push(directed(a.edge, exit.forward));
          travel = { meters, seconds, edges: edges.reverse() };
        }
      }
      if (!travel || travel.meters > limit || travel.seconds > 3 * dt) continue;
      const score = left.scores[i] +
        logTransitionProb(straight, travel.meters, beta);
      if (score > best) {
        best = score;
        back = { i, route: travel.edges };
      }
    }
    right.scores[j] = best + logEmissionProb(b.error, sigma);
    right.prev[j] = back;
  }
  return right.scores.some(Number.isFinite);
}

function decode(stages: Stage[]): string[] {
  if (stages.length < 2) return [];
  const last = stages.at(-1)!.scores;
  let state = last.reduce((best, score, i) => score > last[best] ? i : best, 0);
  const transitions: string[][] = [];
  for (let i = stages.length - 1; i > 0; i--) {
    const previous = stages[i].prev[state]!;
    transitions.push(previous.route);
    state = previous.i;
  }
  const route: string[] = [];
  for (const transition of transitions.reverse()) {
    for (const edge of transition) {
      if (edge !== route.at(-1)) route.push(edge);
    }
  }
  return route;
}

function match(
  observations: Obs[],
  network: ReturnType<typeof readNetwork>,
  period: number,
  beta: number,
  nearestOnly = false,
) {
  const thinned: Obs[] = [];
  let nextSample = observations[0].seconds;
  for (const obs of observations) {
    if (obs.seconds < nextSample) continue;
    nextSample += (1 + Math.floor((obs.seconds - nextSample) / period)) *
      period;
    const previous = thinned.at(-1);
    if (!previous || haversineMeters(previous, obs) >= 2 * sigma) {
      thinned.push(obs);
    }
  }
  const stages = thinned.map((obs): Stage => {
    const candidates = candidatesFor(obs, network.grid);
    // Newson–Krumm §2 uses the nearest road as a geometric comparison.
    // Keep the same directed routing between those independently selected roads.
    if (nearestOnly) candidates.sort((a, b) => a.error - b.error);
    return {
      obs,
      candidates: nearestOnly ? candidates.slice(0, 1) : candidates,
      scores: [],
      prev: [],
    };
  });
  const groups: Stage[][] = [];
  let chain: Stage[] = [];
  for (let i = 0; i < stages.length; i++) {
    const current = stages[i];
    if (chain.length === 0) {
      if (!current.candidates.length) continue;
      current.scores = current.candidates.map((c) =>
        logEmissionProb(c.error, sigma)
      );
      chain.push(current);
      continue;
    }
    if (advance(chain.at(-1)!, current, network.adjacency, beta)) {
      chain.push(current);
      continue;
    }
    // Paper §4.2 removes paired observations and tests each wider bridge.
    let left = chain.length - 2;
    let right = i + 1;
    if (period <= 180) {
      while (
        left >= 0 && right < stages.length &&
        stages[right].obs.seconds - chain[left].obs.seconds <= 180
      ) {
        if (advance(chain[left], stages[right], network.adjacency, beta)) break;
        left--;
        right++;
      }
      if (
        left >= 0 && right < stages.length &&
        stages[right].obs.seconds - chain[left].obs.seconds <= 180
      ) {
        chain.length = left + 1;
        chain.push(stages[right]);
        i = right;
        continue;
      }
    }
    groups.push(chain);
    chain = [];
    i--; // Try starting a fresh trip with current.
  }
  if (chain.length) groups.push(chain);
  return {
    route: groups.flatMap(decode),
    observationsAfterThinning: thinned.length,
    matchedObservations: groups.reduce(
      (n, group) => n + (group.length > 1 ? group.length : 0),
      0,
    ),
    matchedTrips: groups.filter((group) => group.length > 1).length,
  };
}

/** Distance shared by two routes while retaining the order of directed edges. */
export function orderedSharedMeters(
  reference: readonly string[],
  matched: readonly string[],
  length: (edge: string) => number,
): number {
  let previous = new Float64Array(matched.length + 1);
  let current = new Float64Array(matched.length + 1);
  for (const edge of reference) {
    const meters = length(edge);
    for (let j = 0; j < matched.length; j++) {
      current[j + 1] = Math.max(
        previous[j + 1],
        current[j],
        edge === matched[j] ? previous[j] + meters : 0,
      );
    }
    [previous, current] = [current, previous];
  }
  return previous[matched.length];
}

if (import.meta.main) {
  const [datasetDir] = Deno.args;
  if (!datasetDir) {
    throw new Error(
      "Provide the directory containing the three Seattle text files",
    );
  }
  const network = readNetwork(`${datasetDir}/road_network.txt`);
  const observations = rows(`${datasetDir}/gps_data.txt`).map((
    [date, time, lat, lng],
  ): Obs => ({
    seconds: Date.parse(`${date} ${time} UTC`) / 1000,
    lat: Number(lat),
    lng: Number(lng),
  }));
  const truth = rows(`${datasetDir}/ground_truth_route.txt`).map((
    [id, forward],
  ) => `${id}:${forward}`);
  if (
    observations.length !== 7531 || network.edges.size !== 158167 ||
    truth.length !== 576 || observations.some((obs, i) =>
      !Number.isFinite(obs.seconds) ||
      (i > 0 && obs.seconds <= observations[i - 1].seconds)
    )
  ) {
    throw new Error("Unexpected Seattle dataset");
  }
  const length = (id: string) =>
    network.edges.get(id.split(":")[0])!.meters;
  const truthMeters = truth.reduce((n, id) => n + length(id), 0);
  const truthEndpoints = truth.map((id) => {
    const [edgeId, forward] = id.split(":");
    const edge = network.edges.get(edgeId)!;
    return forward === "1" ? [edge.from, edge.to] : [edge.to, edge.from];
  });
  const truthDisconnectedJoins = truthEndpoints.filter(([from], i) =>
    i > 0 && truthEndpoints[i - 1][1] !== from
  ).length;
  for (
    const [period, beta, nearestOnly] of [
      [1, aetronBeta, false],
      [30, aetronBeta, false],
      [1, figure5Beta, false],
      [30, figure5Beta, false],
      [1, aetronBeta, true],
      [30, aetronBeta, true],
    ] as const
  ) {
    const { route, ...counts } = match(
      observations,
      network,
      period,
      beta,
      nearestOnly,
    );
    const tally = new Map<string, number>();
    for (const id of truth) {
      tally.set(id, (tally.get(id) ?? 0) - 1);
    }
    for (const id of route) {
      tally.set(id, (tally.get(id) ?? 0) + 1);
    }
    let extraMeters = 0;
    let missingMeters = 0;
    for (const [id, count] of tally) {
      if (count > 0) {
        extraMeters += count * length(id);
      } else missingMeters -= count * length(id);
    }
    const sharedMeters = orderedSharedMeters(truth, route, length);
    const matchedMeters = route.reduce((sum, edge) =>
      sum + length(edge), 0);
    console.log(JSON.stringify({
      method: nearestOnly ? "nearest_with_routing" : "hmm",
      period,
      beta,
      mergedBoundaryNodes: network.mergedBoundaryNodes,
      truthDisconnectedJoins,
      ...counts,
      referenceEdges: truth.length,
      matchedEdges: route.length,
      exactSequence: route.length === truth.length &&
        route.every((id, i) => id === truth[i]),
      extraMeters,
      missingMeters,
      truthMeters,
      routeMismatchFraction: (extraMeters + missingMeters) / truthMeters,
      orderedRouteMismatchFraction:
        Math.max(0, truthMeters + matchedMeters - 2 * sharedMeters) /
        truthMeters,
    }));
  }
}
