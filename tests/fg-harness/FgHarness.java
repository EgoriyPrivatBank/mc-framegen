import io.homo.superresolution.core.graphics.vulkan.VkReflectionHelper;
import io.homo.superresolution.core.ngx.*;
import org.lwjgl.PointerBuffer;
import org.lwjgl.system.MemoryStack;
import static org.lwjgl.system.MemoryStack.stackPush;
import org.lwjgl.system.MemoryUtil;
import org.lwjgl.vulkan.*;

import java.nio.ByteBuffer;
import java.nio.FloatBuffer;
import java.nio.IntBuffer;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import static org.lwjgl.vulkan.VK10.*;
import static org.lwjgl.vulkan.VK11.*;
import static org.lwjgl.vulkan.VK12.*;
import static org.lwjgl.vulkan.VK13.*;

/**
 * Minimal frame-generation receiver test for ANR FG.
 *
 * Loads ANR's OptiScaler proxy (dxgi.dll) and SuperResolution's Windows NGX native
 * bridge, creates a headless Vulkan device, asks NGX DLSS-G for the frame generation
 * feature and calls NVSDK_NGX_VULKAN_EvaluateFeature in a loop. If ANR is wired up
 * correctly, it receives those frames and writes nr_fg-*.log.
 *
 * args: <path-to-dxgi.dll> <path-to-libSuperResolutionNGX+win64+release.dll> <dataDir> [frames]
 */
public class FgHarness {
    static final int W = 640;
    static final int H = 360;
    static final String PROJECT_ID = "3a799712-b54a-407c-82b0-eb3366f0f1e3";
    static final String ENGINE_VERSION = "11.45.14";

    static VkDevice device;
    static VkQueue queue;
    static long commandPool;
    static VkCommandBuffer commandBuffer;
    static long fence;

    static final class Image {
        long image;
        long memory;
        long view;
        int format;
        int aspect;

        Image(long image, long memory, long view, int format, int aspect) {
            this.image = image;
            this.memory = memory;
            this.view = view;
            this.format = format;
            this.aspect = aspect;
        }
    }

    public static void main(String[] args) {
        if (args.length < 3) {
            System.err.println("usage: FgHarness <dxgi.dll> <ngx.dll> <dataDir> [frames]");
            System.exit(2);
        }
        String optiDll = args[0];
        String ngxDll = args[1];
        String dataDir = args[2];
        int frames = args.length > 3 ? Integer.parseInt(args[3]) : 60;

        try {
            System.out.println("Loading OptiScaler/ANR: " + optiDll);
            System.load(optiDll);
            System.out.println("Loading SR NGX native: " + ngxDll);
            System.load(ngxDll);
            run(dataDir, frames);
        } catch (Throwable t) {
            t.printStackTrace();
            System.exit(1);
        }
    }

    static void run(String dataDir, int frames) {
        try (MemoryStack stack = stackPush()) {
            // ---- instance ----
            VkApplicationInfo appInfo = VkApplicationInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_APPLICATION_INFO)
                    .pApplicationName(stack.UTF8("fg-harness"))
                    .applicationVersion(VK_MAKE_VERSION(1, 0, 0))
                    .pEngineName(stack.UTF8("fg-harness"))
                    .engineVersion(VK_MAKE_VERSION(1, 0, 0))
                    .apiVersion(VK_API_VERSION_1_3);
            VkInstanceCreateInfo instanceCreateInfo = VkInstanceCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO)
                    .pApplicationInfo(appInfo);
            PointerBuffer pInstance = stack.mallocPointer(1);
            check(vkCreateInstance(instanceCreateInfo, null, pInstance), "vkCreateInstance");
            VkInstance instance = new VkInstance(pInstance.get(0), instanceCreateInfo);

            // ---- physical device ----
            IntBuffer count = stack.callocInt(1);
            check(vkEnumeratePhysicalDevices(instance, count, null), "vkEnumeratePhysicalDevices");
            if (count.get(0) == 0) throw new IllegalStateException("no Vulkan device");
            PointerBuffer pDevices = stack.mallocPointer(count.get(0));
            check(vkEnumeratePhysicalDevices(instance, count, pDevices), "vkEnumeratePhysicalDevices2");
            int chosen = 0;
            for (int i = 0; i < count.get(0); i++) {
                VkPhysicalDeviceProperties props = VkPhysicalDeviceProperties.malloc(stack);
                vkGetPhysicalDeviceProperties(new VkPhysicalDevice(pDevices.get(i), instance), props);
                System.out.println("Vulkan device " + i + ": " + props.deviceNameString()
                        + " API " + VK_VERSION_MAJOR(props.apiVersion()) + "." + VK_VERSION_MINOR(props.apiVersion()));
                int dt = props.deviceType();
                if (dt == VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU) chosen = i;
            }
            VkPhysicalDevice physicalDevice = new VkPhysicalDevice(pDevices.get(chosen), instance);

            // ---- query features ----
            VkPhysicalDeviceVulkan12Features features12 = VkPhysicalDeviceVulkan12Features.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES);
            VkPhysicalDeviceVulkan13Features features13 = VkPhysicalDeviceVulkan13Features.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES)
                    .pNext(features12.address());
            VkPhysicalDeviceFeatures2 features2 = VkPhysicalDeviceFeatures2.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2)
                    .pNext(features13.address());
            vkGetPhysicalDeviceFeatures2(physicalDevice, features2);

            // ---- supported extensions ----
            Set<String> availableExtensions = new HashSet<>();
            IntBuffer extCount = stack.callocInt(1);
            vkEnumerateDeviceExtensionProperties(physicalDevice, (ByteBuffer) null, extCount, null);
            VkExtensionProperties.Buffer extProps = VkExtensionProperties.calloc(extCount.get(0), stack);
            vkEnumerateDeviceExtensionProperties(physicalDevice, (ByteBuffer) null, extCount, extProps);
            for (int i = 0; i < extProps.capacity(); i++) availableExtensions.add(extProps.get(i).extensionNameString());
            String[] wanted = {
                    "VK_KHR_external_memory", "VK_KHR_external_memory_win32",
                    "VK_KHR_external_semaphore", "VK_KHR_external_semaphore_win32",
                    "VK_KHR_external_fence_win32", "VK_NV_low_latency2",
                    "VK_KHR_shader_float16_int8", "VK_KHR_16bit_storage", "VK_KHR_8bit_storage",
                    "VK_KHR_shader_integer_dot_product", "VK_KHR_present_id", "VK_KHR_present_wait",
                    "VK_EXT_descriptor_indexing", "VK_KHR_buffer_device_address", "VK_KHR_timeline_semaphore"
            };
            List<ByteBuffer> extNames = new ArrayList<>();
            for (String name : wanted) {
                if (availableExtensions.contains(name)) extNames.add(stack.UTF8(name));
            }
            PointerBuffer extPointers = stack.mallocPointer(extNames.size());
            for (ByteBuffer b : extNames) extPointers.put(b);

            // ---- queue family ----
            IntBuffer qCount = stack.callocInt(1);
            vkGetPhysicalDeviceQueueFamilyProperties(physicalDevice, qCount, null);
            VkQueueFamilyProperties.Buffer qProps = VkQueueFamilyProperties.calloc(qCount.get(0), stack);
            vkGetPhysicalDeviceQueueFamilyProperties(physicalDevice, qCount, qProps);
            int queueFamily = -1;
            for (int i = 0; i < qProps.capacity(); i++) {
                if ((qProps.get(i).queueFlags() & VK_QUEUE_GRAPHICS_BIT) != 0) {
                    queueFamily = i;
                    break;
                }
            }
            if (queueFamily < 0) throw new IllegalStateException("no graphics queue family");

            // ---- device ----
            FloatBuffer priority = stack.floats(1.0f);
            VkDeviceQueueCreateInfo queueCreateInfo = VkDeviceQueueCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO)
                    .queueFamilyIndex(queueFamily)
                    .pQueuePriorities(priority);
            VkDeviceQueueCreateInfo.Buffer queueCreateInfos = VkDeviceQueueCreateInfo.calloc(1, stack);
            queueCreateInfos.get(0).sType(VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO)
                    .queueFamilyIndex(queueFamily)
                    .pQueuePriorities(priority);
            VkDeviceCreateInfo deviceCreateInfo = VkDeviceCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO)
                    .pNext(features2.address())
                    .pQueueCreateInfos(queueCreateInfos)
                    .ppEnabledExtensionNames(extPointers);
            PointerBuffer pDevice = stack.mallocPointer(1);
            check(vkCreateDevice(physicalDevice, deviceCreateInfo, null, pDevice), "vkCreateDevice");
            device = new VkDevice(pDevice.get(0), physicalDevice, deviceCreateInfo);
            PointerBuffer pQueue = stack.mallocPointer(1);
            vkGetDeviceQueue(device, queueFamily, 0, pQueue);
            queue = new VkQueue(pQueue.get(0), device);

            // ---- command pool / buffer / fence ----
            VkCommandPoolCreateInfo poolInfo = VkCommandPoolCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO)
                    .flags(VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT)
                    .queueFamilyIndex(queueFamily);
            java.nio.LongBuffer pPool = stack.mallocLong(1);
            check(vkCreateCommandPool(device, poolInfo, null, pPool), "vkCreateCommandPool");
            commandPool = pPool.get(0);
            VkCommandBufferAllocateInfo allocInfo = VkCommandBufferAllocateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO)
                    .commandPool(commandPool)
                    .level(VK_COMMAND_BUFFER_LEVEL_PRIMARY)
                    .commandBufferCount(1);
            PointerBuffer pCmd = stack.mallocPointer(1);
            check(vkAllocateCommandBuffers(device, allocInfo, pCmd), "vkAllocateCommandBuffers");
            commandBuffer = new VkCommandBuffer(pCmd.get(0), device);
            VkFenceCreateInfo fenceInfo = VkFenceCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_FENCE_CREATE_INFO);
            java.nio.LongBuffer pFence = stack.mallocLong(1);
            check(vkCreateFence(device, fenceInfo, null, pFence), "vkCreateFence");
            fence = pFence.get(0);

            // ---- NGX init ----
            NgxFeatureCommonInfo featureInfo = new NgxFeatureCommonInfo();
            featureInfo.featurePaths = new String[]{dataDir};
            featureInfo.minimumLoggingLevel = NgxConstants.LOGGING_ON;
            featureInfo.loggingCallback = (message, level, feature) ->
                    System.out.println("[NGX " + level + "/" + feature + "] " + message);
            long gipa = VkReflectionHelper.getVkGetInstanceProcAddr();
            long gdpa = device.getCapabilities().vkGetDeviceProcAddr;
            System.out.println("NGX init: instance=0x" + Long.toHexString(instance.address())
                    + " phys=0x" + Long.toHexString(physicalDevice.address())
                    + " dev=0x" + Long.toHexString(device.address())
                    + " gipa=0x" + Long.toHexString(gipa) + " gdpa=0x" + Long.toHexString(gdpa));
            int initResult = NgxVulkan.initWithProjectId(
                    PROJECT_ID, NgxConstants.ENGINE_CUSTOM, ENGINE_VERSION, dataDir,
                    instance.address(), physicalDevice.address(), device.address(),
                    gipa, gdpa, featureInfo, NgxConstants.VERSION_API);
            System.out.println("NVSDK_NGX_VULKAN_Init_with_ProjectID -> " + initResult);
            if (!NgxConstants.succeeded(initResult)) {
                throw new IllegalStateException("NGX init failed: " + initResult);
            }

            // ---- capabilities ----
            NgxParameters capabilities = new NgxParameters();
            int capResult = NgxVulkan.getCapabilityParameters(capabilities);
            System.out.println("GetCapabilityParameters -> " + capResult + " valid=" + capabilities.isValid());
            if (!NgxConstants.succeeded(capResult)) throw new IllegalStateException("no capability params");
            int[] available = new int[1];
            int r1 = capabilities.getInt("FrameGeneration.Available", available);
            long[] maxMulti = new long[1];
            int r2 = capabilities.getUnsignedInt("DLSSG.MultiFrameCountMax", maxMulti);
            int[] featureInit = new int[1], needsDriver = new int[1];
            long[] minMajor = new long[1], minMinor = new long[1];
            capabilities.getInt("FrameGeneration.FeatureInitResult", featureInit);
            capabilities.getInt("FrameGeneration.NeedsUpdatedDriver", needsDriver);
            capabilities.getUnsignedInt("FrameGeneration.MinDriverVersionMajor", minMajor);
            capabilities.getUnsignedInt("FrameGeneration.MinDriverVersionMinor", minMinor);
            System.out.println("DLSS-G available result=" + r1 + " value=" + available[0]
                    + " | MultiFrameCountMax result=" + r2 + " value=" + maxMulti[0]);
            System.out.println("FeatureInitResult=" + featureInit[0] + " needsUpdatedDriver=" + needsDriver[0]
                    + " minDriver=" + minMajor[0] + "." + minMinor[0]);
            capabilities.destroy();

            // ---- resources ----
            Image backbuffer = createImage(W, H, VK_FORMAT_B8G8R8A8_UNORM, VK_IMAGE_ASPECT_COLOR_BIT, true);
            Image hudless = createImage(W, H, VK_FORMAT_B8G8R8A8_UNORM, VK_IMAGE_ASPECT_COLOR_BIT, true);
            Image depth = createImage(W, H, VK_FORMAT_D32_SFLOAT, VK_IMAGE_ASPECT_DEPTH_BIT, false);
            Image motionVectors = createImage(W, H, VK_FORMAT_R16G16_SFLOAT, VK_IMAGE_ASPECT_COLOR_BIT, true);
            Image outputInterpolated = createImage(W, H, VK_FORMAT_B8G8R8A8_UNORM, VK_IMAGE_ASPECT_COLOR_BIT, true);
            Image outputReal = createImage(W, H, VK_FORMAT_B8G8R8A8_UNORM, VK_IMAGE_ASPECT_COLOR_BIT, true);

            NgxImageSubresourceRange colorRange = new NgxImageSubresourceRange();
            colorRange.aspectMask = VK_IMAGE_ASPECT_COLOR_BIT;
            colorRange.levelCount = 1;
            colorRange.layerCount = 1;
            NgxImageSubresourceRange depthRange = new NgxImageSubresourceRange();
            depthRange.aspectMask = VK_IMAGE_ASPECT_DEPTH_BIT;
            depthRange.levelCount = 1;
            depthRange.layerCount = 1;

            NgxResourceVK resBackbuffer = NgxVulkan.createImageViewResourceVK(
                    backbuffer.view, backbuffer.image, colorRange, backbuffer.format, W, H, false);
            NgxResourceVK resDepth = NgxVulkan.createImageViewResourceVK(
                    depth.view, depth.image, depthRange, depth.format, W, H, false);
            NgxResourceVK resMotion = NgxVulkan.createImageViewResourceVK(
                    motionVectors.view, motionVectors.image, colorRange, motionVectors.format, W, H, false);
            NgxResourceVK resHudless = NgxVulkan.createImageViewResourceVK(
                    hudless.view, hudless.image, colorRange, hudless.format, W, H, false);
            NgxResourceVK resInterpolated = NgxVulkan.createImageViewResourceVK(
                    outputInterpolated.view, outputInterpolated.image, colorRange,
                    outputInterpolated.format, W, H, true);
            NgxResourceVK resReal = NgxVulkan.createImageViewResourceVK(
                    outputReal.view, outputReal.image, colorRange, outputReal.format, W, H, true);
            System.out.println("Resources: back=0x" + Long.toHexString(resBackbuffer.nativeAddress())
                    + " depth=0x" + Long.toHexString(resDepth.nativeAddress())
                    + " mv=0x" + Long.toHexString(resMotion.nativeAddress())
                    + " hud=0x" + Long.toHexString(resHudless.nativeAddress())
                    + " out=0x" + Long.toHexString(resInterpolated.nativeAddress())
                    + " real=0x" + Long.toHexString(resReal.nativeAddress()));

            // ---- create feature ----
            NgxParameters fgParams = new NgxParameters();
            int fgParamsResult = NgxVulkan.getCapabilityParameters(fgParams);
            System.out.println("FG params -> " + fgParamsResult + " valid=" + fgParams.isValid());
            NgxDLSSFGCreateParams createParams = new NgxDLSSFGCreateParams();
            createParams.width = W;
            createParams.height = H;
            createParams.nativeBackbufferFormat = VK_FORMAT_B8G8R8A8_UNORM;
            createParams.renderWidth = W;
            createParams.renderHeight = H;
            createParams.dynamicResolutionScaling = false;
            NgxFeature feature = new NgxFeature();

            vkResetCommandBuffer(commandBuffer, 0);
            beginCommandBuffer(stack);
            fgParams.setUnsignedInt("DLSSG.UserInterfaceRecompositionEnabled", 1);
            int createResult = NgxVulkan.createDLSSFG(
                    commandBuffer.address(), 1, 1, feature, fgParams, createParams);
            System.out.println("NVSDK_NGX_VULKAN_CreateFeature(FRAME_GENERATION) -> " + createResult
                    + " featureValid=" + feature.isValid());
            endSubmitWait(stack);
            if (!NgxConstants.succeeded(createResult) || !feature.isValid()) {
                throw new IllegalStateException("create DLSSFG failed: " + createResult);
            }

            // ---- evaluate loop ----
            NgxVKDLSSFGEvalParams evalParams = new NgxVKDLSSFGEvalParams();
            evalParams.backbuffer = resBackbuffer;
            evalParams.depth = resDepth;
            evalParams.motionVectors = resMotion;
            evalParams.hudless = resHudless;
            evalParams.outputInterpolatedFrame = resInterpolated;
            evalParams.outputRealFrame = resReal;

            NgxDLSSFGOptEvalParams opt = new NgxDLSSFGOptEvalParams();
            FloatBuffer identity = MemoryUtil.memAllocFloat(16);
            identity.put(new float[]{1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1});
            identity.flip();
            opt.cameraViewToClip = identity;
            opt.clipToCameraView = identity;
            opt.clipToLensClip = identity;
            opt.clipToPrevClip = identity;
            opt.prevClipToClip = identity;
            opt.jitterOffset[0] = 0.0f;
            opt.jitterOffset[1] = 0.0f;
            opt.motionVectorScale[0] = 1.0f;
            opt.motionVectorScale[1] = 1.0f;
            opt.cameraPosition[0] = 0;
            opt.cameraPosition[1] = 0;
            opt.cameraPosition[2] = 0;
            opt.cameraUp[2] = 1.0f;
            opt.cameraRight[0] = 1.0f;
            opt.cameraForward[2] = 1.0f;
            opt.cameraNear = 0.05f;
            opt.cameraFar = 1000.0f;
            opt.cameraFov = 70.0f;
            opt.cameraAspectRatio = (float) W / (float) H;
            opt.motionVectorsInvalidValue = 1.0e10f;
            opt.colorBuffersHdr = false;
            opt.depthInverted = false;
            opt.cameraMotionIncluded = false;
            opt.orthoProjection = false;

            int lastResult = 0;
            long t0 = System.nanoTime();
            for (int frame = 0; frame < frames; frame++) {
                opt.reset = frame == 0;
                opt.multiFrameCount = 1;
                opt.multiFrameIndex = 1;

                vkResetCommandBuffer(commandBuffer, 0);
                beginCommandBuffer(stack);
                // First frame: transition all plain images to GENERAL; then clear.
                if (frame == 0) {
                    transitionToGeneral(stack, backbuffer, hudless, depth, motionVectors,
                            outputInterpolated, outputReal);
                }
                clearColor(stack, backbuffer.image, VK_IMAGE_ASPECT_COLOR_BIT, 0.25f + 0.001f * frame, 0.5f, 0.75f);
                clearColor(stack, hudless.image, VK_IMAGE_ASPECT_COLOR_BIT, 0.25f + 0.001f * frame, 0.5f, 0.75f);
                clearColor(stack, motionVectors.image, VK_IMAGE_ASPECT_COLOR_BIT, 0.0f, 0.0f, 0.0f);
                clearDepth(stack, depth.image, 1.0f);
                clearColor(stack, outputInterpolated.image, VK_IMAGE_ASPECT_COLOR_BIT, 0.0f, 0.0f, 0.0f);
                clearColor(stack, outputReal.image, VK_IMAGE_ASPECT_COLOR_BIT, 0.0f, 0.0f, 0.0f);
                VkMemoryBarrier.Buffer transitionBarrier = VkMemoryBarrier.calloc(1, stack)
                        .sType(VK_STRUCTURE_TYPE_MEMORY_BARRIER)
                        .srcAccessMask(VK_ACCESS_TRANSFER_WRITE_BIT)
                        .dstAccessMask(VK_ACCESS_MEMORY_READ_BIT | VK_ACCESS_MEMORY_WRITE_BIT);
                vkCmdPipelineBarrier(commandBuffer, VK_PIPELINE_STAGE_TRANSFER_BIT,
                        VK_PIPELINE_STAGE_ALL_COMMANDS_BIT, 0, transitionBarrier, null, null);

                lastResult = NgxVulkan.evaluateDLSSFG(commandBuffer.address(), feature, fgParams,
                        evalParams, opt);
                endSubmitWait(stack);
                if (frame < 3 || (frame + 1) % 10 == 0 || frame == frames - 1) {
                    System.out.println("frame " + (frame + 1) + "/" + frames + " evaluate -> " + lastResult);
                }
                if (!NgxConstants.succeeded(lastResult)) break;
            }
            long elapsed = System.nanoTime() - t0;
            System.out.println("evaluate loop done: lastResult=" + lastResult
                    + " avg per frame " + String.format(java.util.Locale.ROOT, "%.3f ms",
                    elapsed / 1_000_000.0 / Math.max(1, frames)));
            MemoryUtil.memFree(identity);

            // ---- cleanup ----
            System.out.println("Releasing NGX feature");
            System.out.println("releaseFeature -> " + NgxVulkan.releaseFeature(feature));
            fgParams.destroy();
            System.out.println("NGX shutdown -> " + NgxVulkan.shutdown());
            resBackbuffer.close();
            resDepth.close();
            resMotion.close();
            resHudless.close();
            resInterpolated.close();
            resReal.close();
            destroyImage(backbuffer);
            destroyImage(hudless);
            destroyImage(depth);
            destroyImage(motionVectors);
            destroyImage(outputInterpolated);
            destroyImage(outputReal);
            vkDestroyFence(device, fence, null);
            vkDestroyCommandPool(device, commandPool, null);
            vkDestroyDevice(device, null);
            vkDestroyInstance(instance, null);
        }
    }

    static void beginCommandBuffer(MemoryStack stack) {
        VkCommandBufferBeginInfo begin = VkCommandBufferBeginInfo.calloc(stack)
                .sType(VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO)
                .flags(VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT);
        check(vkBeginCommandBuffer(commandBuffer, begin), "vkBeginCommandBuffer");
    }

    static void endSubmitWait(MemoryStack stack) {
        check(vkEndCommandBuffer(commandBuffer), "vkEndCommandBuffer");
        VkSubmitInfo submit = VkSubmitInfo.calloc(stack)
                .sType(VK_STRUCTURE_TYPE_SUBMIT_INFO)
                .pCommandBuffers(stack.pointers(commandBuffer));
        check(vkResetFences(device, fence), "vkResetFences");
        check(vkQueueSubmit(queue, submit, fence), "vkQueueSubmit");
        check(vkWaitForFences(device, fence, true, Long.MAX_VALUE), "vkWaitForFences");
    }

    static Image createImage(int width, int height, int format, int aspect, boolean color) {
        try (MemoryStack stack = stackPush()) {
            int usage = VK_IMAGE_USAGE_TRANSFER_SRC_BIT | VK_IMAGE_USAGE_TRANSFER_DST_BIT
                    | VK_IMAGE_USAGE_SAMPLED_BIT | VK_IMAGE_USAGE_STORAGE_BIT;
            if (color) usage |= VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT;
            else usage |= VK_IMAGE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT;
            VkImageCreateInfo imageInfo = VkImageCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO)
                    .imageType(VK_IMAGE_TYPE_2D)
                    .format(format)
                    .extent(e -> e.width(width).height(height).depth(1))
                    .mipLevels(1)
                    .arrayLayers(1)
                    .samples(VK_SAMPLE_COUNT_1_BIT)
                    .tiling(VK_IMAGE_TILING_OPTIMAL)
                    .usage(usage)
                    .sharingMode(VK_SHARING_MODE_EXCLUSIVE)
                    .initialLayout(VK_IMAGE_LAYOUT_UNDEFINED);
            java.nio.LongBuffer pImage = stack.mallocLong(1);
            check(vkCreateImage(device, imageInfo, null, pImage), "vkCreateImage");
            long image = pImage.get(0);
            VkMemoryRequirements requirements = VkMemoryRequirements.malloc(stack);
            vkGetImageMemoryRequirements(device, image, requirements);
            VkPhysicalDeviceMemoryProperties memProps = VkPhysicalDeviceMemoryProperties.calloc(stack);
            vkGetPhysicalDeviceMemoryProperties(device.getPhysicalDevice(), memProps);
            int memType = -1;
            for (int i = 0; i < memProps.memoryTypeCount(); i++) {
                if ((requirements.memoryTypeBits() & (1 << i)) == 0) continue;
                int flags = memProps.memoryTypes(i).propertyFlags();
                if ((flags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT) != 0) {
                    memType = i;
                    break;
                }
                if (memType < 0) memType = i;
            }
            if (memType < 0) throw new IllegalStateException("no memory type");
            VkMemoryAllocateInfo allocInfo = VkMemoryAllocateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO)
                    .allocationSize(requirements.size())
                    .memoryTypeIndex(memType);
            java.nio.LongBuffer pMemory = stack.mallocLong(1);
            check(vkAllocateMemory(device, allocInfo, null, pMemory), "vkAllocateMemory");
            long memory = pMemory.get(0);
            check(vkBindImageMemory(device, image, memory, 0), "vkBindImageMemory");
            VkImageViewCreateInfo viewInfo = VkImageViewCreateInfo.calloc(stack)
                    .sType(VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO)
                    .viewType(VK_IMAGE_VIEW_TYPE_2D)
                    .format(format)
                    .image(image)
                    .subresourceRange(r -> r.aspectMask(aspect).baseMipLevel(0).levelCount(1)
                            .baseArrayLayer(0).layerCount(1));
            java.nio.LongBuffer pView = stack.mallocLong(1);
            check(vkCreateImageView(device, viewInfo, null, pView), "vkCreateImageView");
            return new Image(image, memory, pView.get(0), format, aspect);
        }
    }

    static void destroyImage(Image img) {
        vkDestroyImageView(device, img.view, null);
        vkDestroyImage(device, img.image, null);
        vkFreeMemory(device, img.memory, null);
    }

    static void transitionToGeneral(MemoryStack stack, Image... images) {
        VkImageMemoryBarrier.Buffer barriers = VkImageMemoryBarrier.calloc(images.length, stack);
        for (int i = 0; i < images.length; i++) {
            Image img = images[i];
            barriers.get(i)
                    .sType(VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER)
                    .srcAccessMask(0)
                    .dstAccessMask(VK_ACCESS_MEMORY_READ_BIT | VK_ACCESS_MEMORY_WRITE_BIT)
                    .oldLayout(VK_IMAGE_LAYOUT_UNDEFINED)
                    .newLayout(VK_IMAGE_LAYOUT_GENERAL)
                    .srcQueueFamilyIndex(VK_QUEUE_FAMILY_IGNORED)
                    .dstQueueFamilyIndex(VK_QUEUE_FAMILY_IGNORED)
                    .image(img.image)
                    .subresourceRange(r -> r.aspectMask(img.aspect).baseMipLevel(0).levelCount(1)
                            .baseArrayLayer(0).layerCount(1));
        }
        vkCmdPipelineBarrier(commandBuffer, VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT,
                VK_PIPELINE_STAGE_ALL_COMMANDS_BIT, 0, null, null, barriers);
    }

    static void clearColor(MemoryStack stack, long image, int aspect, float r, float g, float b) {
        VkClearColorValue color = VkClearColorValue.calloc(stack)
                .float32(0, r).float32(1, g).float32(2, b).float32(3, 1.0f);
        VkImageSubresourceRange.Buffer range = VkImageSubresourceRange.calloc(1, stack)
                .aspectMask(aspect).baseMipLevel(0).levelCount(1).baseArrayLayer(0).layerCount(1);
        vkCmdClearColorImage(commandBuffer, image, VK_IMAGE_LAYOUT_GENERAL, color, range);
    }

    static void clearDepth(MemoryStack stack, long image, float depth) {
        VkClearDepthStencilValue value = VkClearDepthStencilValue.calloc(stack).depth(depth).stencil(0);
        VkImageSubresourceRange.Buffer range = VkImageSubresourceRange.calloc(1, stack)
                .aspectMask(VK_IMAGE_ASPECT_DEPTH_BIT).baseMipLevel(0).levelCount(1)
                .baseArrayLayer(0).layerCount(1);
        vkCmdClearDepthStencilImage(commandBuffer, image, VK_IMAGE_LAYOUT_GENERAL, value, range);
    }

    static void check(int result, String what) {
        if (result != VK_SUCCESS) throw new IllegalStateException(what + " failed: " + result);
    }
}
