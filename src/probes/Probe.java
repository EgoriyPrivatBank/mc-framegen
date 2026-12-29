import org.lwjgl.glfw.*;
import org.lwjgl.opengl.*;
import org.lwjgl.vulkan.*;
import org.lwjgl.system.*;
import org.lwjgl.PointerBuffer;
import java.nio.*;
import static org.lwjgl.glfw.GLFW.*;
import static org.lwjgl.opengl.GL11.*;
import static org.lwjgl.opengl.GL30.*;
import static org.lwjgl.vulkan.VK10.*;

public class Probe {
    public static void main(String[] args) {
        System.out.println("os.name=" + System.getProperty("os.name") + " java=" + System.getProperty("java.version"));
        System.out.println("WINEPREFIX=" + System.getenv("WINEPREFIX"));
        if (!GLFW.glfwInit()) { System.out.println("GLFW init failed"); return; }
        GLFW.glfwWindowHint(GLFW_VISIBLE, GLFW_FALSE);
        GLFW.glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 4);
        GLFW.glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 5);
        GLFW.glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);
        long win = GLFW.glfwCreateWindow(64, 64, "probe", 0, 0);
        System.out.println("window=" + win);
        if (win == 0) return;
        GLFW.glfwMakeContextCurrent(win);
        GL.createCapabilities();
        System.out.println("GL_VENDOR=" + glGetString(GL_VENDOR));
        System.out.println("GL_RENDERER=" + glGetString(GL_RENDERER));
        System.out.println("GL_VERSION=" + glGetString(GL_VERSION));
        GLCapabilities cap = GL.getCapabilities();
        System.out.println("EXT_memory_object=" + cap.GL_EXT_memory_object
            + " EXT_memory_object_win32=" + cap.GL_EXT_memory_object_win32
            + " EXT_memory_object_fd=" + cap.GL_EXT_memory_object_fd
            + " EXT_semaphore=" + cap.GL_EXT_semaphore
            + " EXT_semaphore_win32=" + cap.GL_EXT_semaphore_win32
            + " EXT_semaphore_fd=" + cap.GL_EXT_semaphore_fd);
        int n = glGetInteger(GL_NUM_EXTENSIONS);
        for (int i = 0; i < n; i++) {
            String e = glGetStringi(GL_EXTENSIONS, i);
            if (e != null && e.contains("memory_object")) System.out.println("  ext " + e);
        }
        GLFW.glfwDestroyWindow(win);
        GLFW.glfwTerminate();
        // Vulkan
        try (MemoryStack stack = MemoryStack.stackPush()) {
            VkApplicationInfo ai = VkApplicationInfo.calloc(stack).sType$Default()
                .pApplicationName(stack.UTF8("probe")).apiVersion(VK_MAKE_VERSION(1, 2, 0));
            VkInstanceCreateInfo ci = VkInstanceCreateInfo.calloc(stack).sType$Default().pApplicationInfo(ai);
            PointerBuffer pInstance = stack.mallocPointer(1);
            int r = vkCreateInstance(ci, null, pInstance);
            System.out.println("vkCreateInstance=" + r);
            if (r != VK_SUCCESS) return;
            VkInstance inst = new VkInstance(pInstance.get(0), ci);
            IntBuffer count = stack.callocInt(1);
            r = vkEnumeratePhysicalDevices(inst, count, null);
            System.out.println("vkEnumeratePhysicalDevices=" + r + " count=" + count.get(0));
            PointerBuffer devs = stack.mallocPointer(count.get(0));
            vkEnumeratePhysicalDevices(inst, count, devs);
            for (int i = 0; i < count.get(0); i++) {
                VkPhysicalDevice pd = new VkPhysicalDevice(devs.get(i), inst);
                VkPhysicalDeviceProperties props = VkPhysicalDeviceProperties.calloc(stack);
                vkGetPhysicalDeviceProperties(pd, props);
                System.out.println("  device " + props.deviceNameString() + " api " + VK_VERSION_MAJOR(props.apiVersion()) + "." + VK_VERSION_MINOR(props.apiVersion()) + "." + VK_VERSION_PATCH(props.apiVersion()));
                IntBuffer ec = stack.callocInt(1);
                vkEnumerateDeviceExtensionProperties(pd, (ByteBuffer) null, ec, null);
                VkExtensionProperties.Buffer eps = VkExtensionProperties.calloc(ec.get(0), stack);
                vkEnumerateDeviceExtensionProperties(pd, (ByteBuffer) null, ec, eps);
                for (int j = 0; j < eps.capacity(); j++) {
                    String name = eps.get(j).extensionNameString();
                    if (name.contains("external_memory") || name.contains("external_semaphore") || name.contains("low_latency") || name.contains("swapchain")) System.out.println("    " + name);
                }
            }
            vkDestroyInstance(inst, null);
        } catch (Throwable t) { System.out.println("VK error: " + t); }
    }
}
