import com.epitomehub.chessverse.NativeLibraryInventory;
import java.nio.file.*;
import java.util.*;
import java.util.zip.*;

/** JVM tests against the actual compiled Android inventory helper; no mocked implementation. */
public class NativeLibraryInventoryTest {
    static Path root;
    static int passed;
    static String zip(String name, String... entries) throws Exception {
        Path path = root.resolve(name);
        try (var out = new ZipOutputStream(Files.newOutputStream(path))) {
            for (String entry : entries) {
                out.putNextEntry(new ZipEntry(entry));
                out.write(new byte[] {1, 2, 3});
                out.closeEntry();
            }
        }
        return path.toString();
    }
    static void check(boolean expected, String label, String directory, boolean debug, String... archives) {
        boolean actual = NativeLibraryInventory.INSTANCE.complete(directory, Arrays.asList(archives), List.of("arm64-v8a"), debug);
        if (expected != actual) throw new AssertionError(label + ": " + actual);
        passed++;
        System.out.println("PASS " + label);
    }
    public static void main(String[] args) throws Exception {
        root = Files.createTempDirectory(Path.of(args[0]), "native-inventory-");
        String engine = zip("engine.apk", "lib/arm64-v8a/libflutter.so");
        String app = zip("app.apk", "lib/arm64-v8a/libapp.so");
        String wrong = zip("wrong.apk", "lib/armeabi-v7a/libflutter.so", "lib/armeabi-v7a/libapp.so");
        check(false, "missing engine", null, true);
        check(true, "debug does not require AOT", null, true, engine);
        check(false, "release requires AOT", null, false, engine);
        check(true, "release split APKs", null, false, engine, app);
        check(false, "wrong ABI rejected", null, false, wrong);
        check(false, "mixed ABIs rejected", null, false, engine, wrong);
        Path corrupt = root.resolve("corrupt.apk");
        Files.writeString(corrupt, "not an archive");
        check(false, "corrupt archive handled", null, false, corrupt.toString());
        check(true, "irrelevant corrupt split tolerated", null, false, corrupt.toString(), engine, app);
        Path nativeDir = Files.createDirectory(root.resolve("native"));
        Files.write(nativeDir.resolve("libflutter.so"), new byte[] {1});
        check(false, "incomplete extracted release", nativeDir.toString(), false);
        Files.write(nativeDir.resolve("libapp.so"), new byte[] {1});
        check(true, "complete extracted release", nativeDir.toString(), false);
        Files.write(nativeDir.resolve("libflutter.so"), new byte[0]);
        check(false, "empty extracted engine rejected", nativeDir.toString(), false);
        System.out.println(passed + " native inventory tests passed");
    }
}
