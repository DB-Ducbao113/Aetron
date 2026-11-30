// Run a pinned Google checkout's src/index.ts against the public replay JSON.
import { pathToFileURL } from "node:url";

type Point = { lat: number; lng: number };
type Session = {
  session: string;
  worker_input: { workout: { filtered_route_json: Point[][] } };
};

const [googleSource, replayJson] = Deno.args;
if (!googleSource || !replayJson) {
  throw new Error("Pass Google's src/index.ts and the public GPS replay JSON");
}
const { encode } = await import(pathToFileURL(googleSource).href);
const { sessions } = JSON.parse(Deno.readTextFileSync(replayJson)) as {
  sessions: Session[];
};
console.log(JSON.stringify(Object.fromEntries(sessions.map((row) => [
  row.session,
  row.worker_input.workout.filtered_route_json.map((segment) =>
    encode(segment, 6)
  ),
]))));
