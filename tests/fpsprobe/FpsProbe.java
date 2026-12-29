import org.lwjgl.glfw.*;
import org.lwjgl.opengl.*;
import static org.lwjgl.glfw.GLFW.*;
import static org.lwjgl.opengl.GL11.*;
import static org.lwjgl.system.MemoryUtil.*;

public class FpsProbe {
    public static void main(String[] a) {
        if (!glfwInit()) { System.out.println("GLFW init failed"); return; }
        glfwDefaultWindowHints();
        glfwWindowHint(GLFW_VISIBLE, GLFW_TRUE);
        glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 3);
        glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 3);
        glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);
        long w = glfwCreateWindow(1920, 1080, (a.length>0?a[0]:"mc-framegen-fps"), NULL, NULL);
        if (w == NULL) { System.out.println("window failed"); glfwTerminate(); return; }
        glfwMakeContextCurrent(w);
        GL.createCapabilities();
        glfwSwapInterval(0);
        System.out.println("GL_RENDERER=" + glGetString(GL_RENDERER));
        long t0 = System.nanoTime(), last = t0; int frames = 0, sec = 0;
        while (true) {
            glClearColor(0.1f, 0.2f, 0.3f, 1f); glClear(GL_COLOR_BUFFER_BIT);
            glfwSwapBuffers(w);
            frames++;
            long now = System.nanoTime();
            if (now - last >= 1_000_000_000L) {
                System.out.println("fps=" + frames + " sec=" + sec); System.out.flush();
                frames = 0; last = now; sec++;
                if (sec >= 8) break;
            }
            glfwPollEvents();
        }
        glfwDestroyWindow(w); glfwTerminate();
    }
}
