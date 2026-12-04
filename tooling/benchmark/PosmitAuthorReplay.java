import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.Locale;
import onethreeseven.datastructures.model.STTrajectory;
import onethreeseven.geo.projection.ProjectionEquirectangular;
import onethreeseven.stopmove.algorithm.POSMIT;

/** Pass coordinates through the unmodified author implementation. */
public class PosmitAuthorReplay {
    public static void main(String[] args) throws Exception {
        var trajectories = new LinkedHashMap<String, STTrajectory>();
        for (String line : Files.readAllLines(Path.of(args[0]))) {
            String[] row = line.split(",");
            var trajectory = trajectories.computeIfAbsent(row[0],
                    key -> new STTrajectory(false, new ProjectionEquirectangular()));
            var time = LocalDateTime.ofInstant(
                    Instant.ofEpochMilli(Long.parseLong(row[1])), ZoneOffset.UTC);
            trajectory.addGeographic(new double[] {
                    Double.parseDouble(row[2]), Double.parseDouble(row[3])
            }, time);
        }

        POSMIT author = new POSMIT();
        for (var entry : trajectories.entrySet()) {
            String name = entry.getKey();
            var trajectory = entry.getValue();
            // The short-walk configuration from the author's Figure 5.3.
            print(name, "short-walk", author.run(trajectory, 4, 0.6), 0.2);

            double variance = author.estimateStopVariance(trajectory);
            int radius = author.estimateSearchRadius(trajectory, variance);
            double[] probabilities = author.run(trajectory, radius, variance);
            double cutoff;
            try {
                cutoff = author.estimateMinStopPr(probabilities);
            } catch (IllegalStateException e) {
                System.out.printf("%s auto unavailable (%s)%n", name, e.getMessage());
                continue;
            }
            print(name, "auto", probabilities, cutoff);
        }
    }

    private static void print(String name, String protocol, double[] probabilities, double cutoff) {
        long stopped = Arrays.stream(probabilities).filter(value -> value >= cutoff).count();
        System.out.printf(Locale.ROOT, "%s %s %d/%d cutoff=%.8f%n",
                name, protocol, stopped, probabilities.length, cutoff);
    }
}
