import java.io.BufferedReader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import uk.ac.ox.eng.stepcounter.StepCounter;

/** Replays the Oxford authors' Java StepCounter on their validation CSV files. */
public final class OxfordPaperReplay {
    public static void main(String[] args) throws Exception {
        if (args.length != 1) {
            throw new IllegalArgumentException("Expected the Oxford validation directory");
        }
        List<Path> traces;
        try (var files = Files.list(Path.of(args[0]))) {
            traces = files.filter(p -> p.getFileName().toString().endsWith(".csv"))
                    .sorted()
                    .toList();
        }
        if (traces.size() != 12) {
            throw new IllegalArgumentException("Expected all 12 Oxford validation traces");
        }
        System.out.println("file,reference_steps,recorded_author_steps,replayed_java_steps");
        for (Path trace : traces) {
            replay(trace);
        }
    }

    private static void replay(Path trace) throws Exception {
        var counter = new StepCounter(100);
        var finished = new CountDownLatch(1);
        counter.setOnFinishedProcessingListener(finished::countDown);
        int firstReference;
        int firstAuthor;
        int lastReference;
        int lastAuthor;
        try (BufferedReader reader = Files.newBufferedReader(trace)) {
            String[] first = reader.readLine().split(",", -1);
            firstReference = Integer.parseInt(first[5]);
            firstAuthor = Integer.parseInt(first[4]);
            lastReference = firstReference;
            lastAuthor = firstAuthor;
            counter.start();
            try {
                feed(counter, first);
                for (String line; (line = reader.readLine()) != null;) {
                    String[] fields = line.split(",", -1);
                    feed(counter, fields);
                    lastReference = Integer.parseInt(fields[5]);
                    lastAuthor = Integer.parseInt(fields[4]);
                }
            } finally {
                counter.stop();
            }
        }
        if (!finished.await(30, TimeUnit.SECONDS)) {
            System.err.println("Oxford Java processing timed out: " + trace);
            System.exit(1);
        }
        System.out.printf("%s,%d,%d,%d%n", trace.getFileName(),
                lastReference - firstReference, lastAuthor - firstAuthor, counter.getSteps());
    }

    private static void feed(StepCounter counter, String[] fields) {
        counter.processSample(Long.parseLong(fields[0]), new float[] {
                Float.parseFloat(fields[1]), Float.parseFloat(fields[2]), Float.parseFloat(fields[3])
        });
    }
}
