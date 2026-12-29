package mc.framegen;

import java.io.IOException;
import java.lang.instrument.Instrumentation;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;
import java.time.LocalDateTime;

/**
 * Optional opt-in frame generation loader for the Wine (Windows Java) profile.
 *
 * Enabled only when the launcher passes -javaagent:fg-agent.jar together with
 * -Dmc.framegen.optiscaler=<path to OptiScaler dxgi.dll>. Never crashes the game:
 * every failure is logged and the game continues without frame generation.
 */
public final class FgAgent {
    private static final String PREFIX = "[mc-framegen] ";

    private FgAgent() {}

    public static void premain(String args, Instrumentation inst) {
        try {
            if (Boolean.getBoolean("mc.framegen.watchdog")) {
                startWatchdog(System.getProperty("mc.framegen.gameDir", "."));
            }
            run();
        } catch (Throwable t) {
            log("agent failed, frame generation disabled: " + t);
        }
    }

    private static void run() {
        String dll = System.getProperty("mc.framegen.optiscaler", "");
        String gameDir = System.getProperty("mc.framegen.gameDir", ".");
        String os = System.getProperty("os.name", "?");
        log("start: os=" + os + " java=" + System.getProperty("java.version") + " dll=" + dll);

        if (!os.toLowerCase().contains("windows")) {
            log("not a Windows JVM (this profile is Wine-only); frame generation disabled");
            return;
        }
        if (Boolean.getBoolean("mc.framegen.disable")) {
            log("disabled by -Dmc.framegen.disable=true");
            return;
        }
        if (isVrActive(gameDir)) {
            log("VR detected -> frame generation disabled");
            return;
        }
        if (dll.isEmpty()) {
            log("no -Dmc.framegen.optiscaler given; frame generation stays off");
            return;
        }
        Path path = Paths.get(dll);
        if (!Files.isRegularFile(path)) {
            log("OptiScaler DLL not found: " + path + "; frame generation stays off");
            return;
        }
        try {
            System.load(path.toAbsolutePath().toString());
            log("OptiScaler loaded: " + path);
        } catch (Throwable t) {
            log("could not load OptiScaler (" + t + "); frame generation stays off");
        }
    }

    /** Diagnostic only: periodic Java thread dump while a frame generation run hangs. */
    private static void startWatchdog(String gameDir) {
        Thread t = new Thread(() -> {
            StringBuilder last = new StringBuilder();
            while (true) {
                try {
                    Thread.sleep(30000L);
                    last.setLength(0);
                    last.append("\n===== ").append(LocalDateTime.now()).append(" =====\n");
                    for (var e : Thread.getAllStackTraces().entrySet()) {
                        Thread th = e.getKey();
                        if (!th.getName().contains("Render") && !th.getName().equals("main")
                                && !th.getName().startsWith("Server") && !th.getName().equals("Client tick")) {
                            continue;
                        }
                        last.append('"').append(th.getName()).append("\" state=").append(th.getState()).append('\n');
                        for (StackTraceElement el : e.getValue()) last.append("    at ").append(el).append('\n');
                    }
                    Files.writeString(Paths.get(gameDir, "logs", "mc-framegen-stacks.log"), last.toString(),
                            StandardCharsets.UTF_8, StandardOpenOption.CREATE, StandardOpenOption.APPEND);
                } catch (Throwable ignored) {}
            }
        }, "mc-framegen-watchdog");
        t.setDaemon(true);
        t.start();
        log("watchdog started");
    }

    /** Best-effort VR guard: explicit flag, plus SteamVR processes if visible. */
    private static boolean isVrActive(String gameDir) {
        if (Boolean.getBoolean("mc.framegen.vr")) return true;
        try {
            if (Files.exists(Paths.get(gameDir, "mc-framegen-vr.flag"))) return true;
        } catch (Throwable ignored) {}
        try {
            boolean running = ProcessHandle.allProcesses().anyMatch(p -> {
                String c = p.info().command().orElse("").toLowerCase();
                return c.contains("vrserver") || c.contains("vrmonitor") || c.contains("vrdashboard");
            });
            if (running) return true;
        } catch (Throwable ignored) {}
        // Under Wine the Linux host is visible as Z:\proc; SteamVR runs natively on the host.
        try {
            Path proc = Files.isDirectory(Paths.get("Z:\\proc")) ? Paths.get("Z:\\proc") : Paths.get("/proc");
            if (Files.isDirectory(proc)) {
                try (var dirs = Files.list(proc)) {
                    for (Path d : (Iterable<Path>) dirs::iterator) {
                        Path comm = d.resolve("comm");
                        if (!Files.isRegularFile(comm)) continue;
                        try {
                            String c = Files.readString(comm).trim().toLowerCase();
                            if (c.startsWith("vrserver") || c.startsWith("vrmonitor")
                                    || c.startsWith("vrdashboard") || c.startsWith("steamvr")) {
                                return true;
                            }
                        } catch (Throwable ignored) {}
                    }
                }
            }
        } catch (Throwable ignored) {}
        return false;
    }

    private static void log(String msg) {
        String line = LocalDateTime.now() + " " + PREFIX + msg;
        System.err.println(line);
        String gameDir = System.getProperty("mc.framegen.gameDir", ".");
        try {
            Path dir = Paths.get(gameDir, "logs");
            Files.createDirectories(dir);
            Files.write(dir.resolve("mc-framegen-agent.log"),
                    (line + System.lineSeparator()).getBytes(StandardCharsets.UTF_8),
                    StandardOpenOption.CREATE, StandardOpenOption.APPEND);
        } catch (IOException ignored) {}
    }
}
