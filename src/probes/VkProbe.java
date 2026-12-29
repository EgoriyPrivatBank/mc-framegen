import org.lwjgl.PointerBuffer;
import org.lwjgl.system.MemoryStack;
import org.lwjgl.vulkan.*;
import java.nio.IntBuffer;
import static org.lwjgl.vulkan.VK10.*;

public class VkProbe {
    public static void main(String[] args) {
        try (MemoryStack stack = MemoryStack.stackPush()) {
            VkApplicationInfo ai = VkApplicationInfo.calloc(stack).sType(VK_STRUCTURE_TYPE_APPLICATION_INFO).apiVersion(VK_MAKE_VERSION(1, 2, 0));
            VkInstanceCreateInfo ci = VkInstanceCreateInfo.calloc(stack).sType(VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO).pApplicationInfo(ai);
            PointerBuffer p = stack.mallocPointer(1);
            int r = vkCreateInstance(ci, null, p);
            System.out.println("create=" + r);
            VkInstance inst = new VkInstance(p.get(0), ci);
            IntBuffer cnt = stack.callocInt(1);
            r = vkEnumeratePhysicalDevices(inst, cnt, null);
            System.out.println("enum=" + r + " count=" + cnt.get(0));
            if (cnt.get(0) > 0) {
                PointerBuffer devs = stack.mallocPointer(cnt.get(0));
                r = vkEnumeratePhysicalDevices(inst, cnt, devs);
                for (int i = 0; i < cnt.get(0); i++) {
                    VkPhysicalDeviceProperties props = VkPhysicalDeviceProperties.malloc(stack);
                    vkGetPhysicalDeviceProperties(new VkPhysicalDevice(devs.get(i), inst), props);
                    System.out.println("device=" + props.deviceNameString() + " api=" + VK_VERSION_MAJOR(props.apiVersion()) + "." + VK_VERSION_MINOR(props.apiVersion()) + " type=" + props.deviceType());
                    IntBuffer ec = stack.callocInt(1);
                    vkEnumerateDeviceExtensionProperties(new VkPhysicalDevice(devs.get(i), inst), (java.nio.ByteBuffer) null, ec, null);
                    VkExtensionProperties.Buffer eps = VkExtensionProperties.calloc(ec.get(0), stack);
                    vkEnumerateDeviceExtensionProperties(new VkPhysicalDevice(devs.get(i), inst), (java.nio.ByteBuffer) null, ec, eps);
                    for (int j = 0; j < eps.capacity(); j++) {
                        String n = eps.get(j).extensionNameString();
                        if (n.contains("external_memory") || n.contains("external_semaphore") || n.contains("low_latency")) System.out.println("  " + n);
                    }
                }
            }
            vkDestroyInstance(inst, null);
        }
    }
}
